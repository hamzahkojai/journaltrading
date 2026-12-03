//+------------------------------------------------------------------+
//|                                        TradingJournalSync.mq5    |
//|  Auto sync closed trades MT5 -> Trading Journal app (Netlify)    |
//|                                                                  |
//|  SETUP:                                                          |
//|  1. Tools > Options > Expert Advisors > tick "Allow WebRequest"  |
//|     tambah URL site kau, cth: https://nama-site.netlify.app      |
//|  2. Compile EA ni, drag ke mana-mana chart (satu chart je cukup) |
//|  3. Paste SyncURL & SyncKey (dari app > Tetapan) dalam Inputs    |
//|  4. Tick "Allow Algo Trading" tak perlu - EA ni tak buka trade   |
//+------------------------------------------------------------------+
#property copyright   "Trading Journal"
#property version     "1.10"
#property description "Hantar closed trades, balance & beza harian ke Trading Journal app. EA ni TAK buka / tutup trade."

input string SyncURL       = "https://NAMA-SITE.netlify.app/api/sync"; // URL dari app (Tetapan)
input string SyncKey       = "PASTE-SYNC-KEY";                         // Sync Key dari app
input int    FirstSyncDays = 90;   // Hari ke belakang masa sync pertama
input int    RecentDays    = 7;    // Hari ke belakang untuk sync biasa
input int    IntervalSec   = 30;   // Semak setiap (saat)
input bool   XM_AutoDST    = true; // Server GMT+2/+3 (XM, EET). False = guna offset semasa
input bool   SendBeza      = true;        // Hantar High 9:15 & 10:15 (beza harian)
input string BezaSymbol    = "";          // Kosong = simbol chart ni (cth GOLDmicro)
input string BezaTime1     = "09:15";     // Masa server candle pertama
input string BezaTime2     = "10:15";     // Masa server candle kedua

struct PosRec
  {
   ulong    pos;
   string   sym;
   int      side;      // 0 buy, 1 sell
   double   lots;
   double   outLots;
   datetime ot;
   datetime ct;
   double   op;
   double   cp;
   double   profit;
   double   comm;
   double   swap;
   bool     closed;
  };

PosRec   P[];
bool     g_firstDone = false;
bool     g_pending   = true;
int      g_lastDeals = -1;
datetime g_lastSend  = 0;
int      g_off       = 7200;
string   g_bezaSent  = "";
bool     g_fast      = false;
#define  GV_LAST "TJSync_LastOK"   // masa sync berjaya terakhir (kekal walau MT5 ditutup)

//+------------------------------------------------------------------+
int OnInit()
  {
   if(StringFind(SyncURL, "NAMA-SITE") >= 0 || StringFind(SyncKey, "PASTE") >= 0)
     {
      Alert("Trading Journal Sync: isi SyncURL & SyncKey dulu dalam Inputs EA");
      return INIT_PARAMETERS_INCORRECT;
     }
   EventSetTimer(3);            // cubaan pertama cepat (3 saat lepas MT5 buka)
   g_pending = true;
   g_fast    = true;
   Comment("Trading Journal Sync: tunggu MT5 connect...");
   return INIT_SUCCEEDED;
  }
void OnDeinit(const int reason) { EventKillTimer(); Comment(""); }

bool g_wasConn = true;
void CheckReconnect()
  {
   bool c = (bool)TerminalInfoInteger(TERMINAL_CONNECTED);
   if(c && !g_wasConn) g_pending = true;   // baru connect semula (lepas sleep) -> sync terus
   g_wasConn = c;
  }

void OnTradeTransaction(const MqlTradeTransaction &trans, const MqlTradeRequest &request, const MqlTradeResult &result)
  {
   if(trans.type == TRADE_TRANSACTION_DEAL_ADD) g_pending = true;
  }

//+------------------------------------------------------------------+
void OnTimer()
  {
   CheckReconnect();
   // tunggu sampai MT5 betul-betul connect ke server (lepas laptop hidup / bangun dari sleep)
   if(!TerminalInfoInteger(TERMINAL_CONNECTED) || AccountInfoInteger(ACCOUNT_LOGIN) == 0)
     {
      Comment("Trading Journal Sync: tunggu MT5 connect...");
      return;
     }
   datetime now  = TimeCurrent();
   // kejar trade yang tertinggal: kira berapa hari sejak sync terakhir berjaya
   int days = RecentDays;
   if(GlobalVariableCheck(GV_LAST))
     {
      int gap = (int)((TimeLocal() - (datetime)GlobalVariableGet(GV_LAST)) / 86400) + 2;
      days = MathMax(days, MathMin(gap, 365));
     }
   else days = FirstSyncDays;
   if(!g_firstDone) days = MathMax(days, RecentDays);
   if(!HistorySelect(now - (datetime)days * 86400, now + 86400)) return;
   int total = HistoryDealsTotal();
   // hantar bila ada deal baru, atau heartbeat setiap 5 minit (update balance)
   bool bezaDue = SendBeza && g_bezaSent != TimeToString(now, TIME_DATE) && BezaJson() != "";
   if(!g_pending && !bezaDue && total == g_lastDeals && TimeLocal() - g_lastSend < 300) return;
   if(SendTrades(total))
     {
      GlobalVariableSet(GV_LAST, (double)TimeLocal()); GlobalVariablesFlush();
      if(g_fast) { g_fast = false; EventKillTimer(); EventSetTimer(MathMax(5, IntervalSec)); }
      g_firstDone = true;
      g_pending   = false;
      g_lastDeals = total;
      g_lastSend  = TimeLocal();
      if(bezaDue) g_bezaSent = TimeToString(now, TIME_DATE);
     }
  }

//+------------------------------------------------------------------+
//| High M1 pada masa server tertentu hari ni -> JSON beza           |
//+------------------------------------------------------------------+
double HighAt(string sym, datetime t)
  {
   int sh = iBarShift(sym, PERIOD_M1, t, true);
   if(sh < 0) return 0;
   return iHigh(sym, PERIOD_M1, sh);
  }
string BezaJson()
  {
   if(!SendBeza) return "";
   string sym = (BezaSymbol == "") ? _Symbol : BezaSymbol;
   datetime now = TimeCurrent();
   string d = TimeToString(now, TIME_DATE);           // "2026.11.24"
   datetime t1 = StringToTime(d + " " + BezaTime1);
   datetime t2 = StringToTime(d + " " + BezaTime2);
   if(now < t2 + 60) return "";                         // tunggu candle 10:15 M1 tutup
   double h1 = HighAt(sym, t1), h2 = HighAt(sym, t2);
   if(h1 <= 0 || h2 <= 0) return "";
   StringReplace(d, ".", "-");
   int dg = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
   return StringFormat(",\"beza\":{\"date\":\"%s\",\"h915\":%s,\"h1015\":%s}", d, DoubleToString(h1, dg), DoubleToString(h2, dg));
  }

//+------------------------------------------------------------------+
datetime LastSunday(int year, int month)
  {
   MqlDateTime d;
   ZeroMemory(d);
   d.year = (month == 12) ? year + 1 : year;
   d.mon  = (month == 12) ? 1 : month + 1;
   d.day  = 1;
   datetime t = StructToTime(d) - 86400;   // hari terakhir bulan tu
   MqlDateTime x;
   TimeToStruct(t, x);
   return t - (datetime)x.day_of_week * 86400;
  }
int OffsetFor(datetime srv)
  {
   if(!XM_AutoDST) return g_off;
   MqlDateTime s;
   TimeToStruct(srv, s);
   datetime a = LastSunday(s.year, 3) + 3 * 3600;   // ~01:00 UTC
   datetime b = LastSunday(s.year, 10) + 4 * 3600;  // ~01:00 UTC
   return (srv >= a && srv < b) ? 10800 : 7200;
  }
string Esc(string s)
  {
   StringReplace(s, "\\", "\\\\");
   StringReplace(s, "\"", "\\\"");
   return s;
  }
int FindPos(ulong id)
  {
   int n = ArraySize(P);
   for(int i = 0; i < n; i++) if(P[i].pos == id) return i;
   ArrayResize(P, n + 1);
   P[n].pos = id; P[n].sym = ""; P[n].side = -1; P[n].lots = 0; P[n].outLots = 0;
   P[n].ot = 0; P[n].ct = 0; P[n].op = 0; P[n].cp = 0;
   P[n].profit = 0; P[n].comm = 0; P[n].swap = 0; P[n].closed = false;
   return n;
  }

//+------------------------------------------------------------------+
bool SendTrades(int total)
  {
   int measured = (int)(TimeTradeServer() - TimeGMT());
   g_off = (int)MathRound(measured / 1800.0) * 1800;

   ArrayResize(P, 0);
   for(int i = 0; i < total; i++)
     {
      ulong tk = HistoryDealGetTicket(i);
      if(tk == 0) continue;
      long type = HistoryDealGetInteger(tk, DEAL_TYPE);
      if(type != DEAL_TYPE_BUY && type != DEAL_TYPE_SELL) continue;  // skip deposit/withdraw
      ulong    pid   = (ulong)HistoryDealGetInteger(tk, DEAL_POSITION_ID);
      long     entry = HistoryDealGetInteger(tk, DEAL_ENTRY);
      double   vol   = HistoryDealGetDouble(tk, DEAL_VOLUME);
      double   price = HistoryDealGetDouble(tk, DEAL_PRICE);
      datetime t     = (datetime)HistoryDealGetInteger(tk, DEAL_TIME);
      int k = FindPos(pid);
      P[k].sym     = HistoryDealGetString(tk, DEAL_SYMBOL);
      P[k].profit += HistoryDealGetDouble(tk, DEAL_PROFIT);
      P[k].comm   += HistoryDealGetDouble(tk, DEAL_COMMISSION) + HistoryDealGetDouble(tk, DEAL_FEE);
      P[k].swap   += HistoryDealGetDouble(tk, DEAL_SWAP);
      if(entry == DEAL_ENTRY_IN)
        {
         P[k].side = (type == DEAL_TYPE_BUY) ? 0 : 1;
         P[k].lots += vol;
         if(P[k].ot == 0 || t < P[k].ot) { P[k].ot = t; P[k].op = price; }
        }
      else if(entry == DEAL_ENTRY_OUT || entry == DEAL_ENTRY_OUT_BY || entry == DEAL_ENTRY_INOUT)
        {
         P[k].outLots += vol;
         if(t >= P[k].ct) { P[k].ct = t; P[k].cp = price; }
         P[k].closed = true;
         if(P[k].side < 0) P[k].side = (type == DEAL_TYPE_BUY) ? 1 : 0;  // tutup dengan BUY = asal SELL
        }
     }

   string cur = AccountInfoString(ACCOUNT_CURRENCY);
   string json = StringFormat("{\"account\":{\"login\":%I64d,\"server\":\"%s\",\"name\":\"%s\",\"currency\":\"%s\",\"balance\":%.2f,\"equity\":%.2f},\"trades\":[",
                              AccountInfoInteger(ACCOUNT_LOGIN), Esc(AccountInfoString(ACCOUNT_SERVER)), Esc(AccountInfoString(ACCOUNT_NAME)),
                              cur, AccountInfoDouble(ACCOUNT_BALANCE), AccountInfoDouble(ACCOUNT_EQUITY));
   long login = AccountInfoInteger(ACCOUNT_LOGIN);
   int  sent  = 0;
   for(int i = 0; i < ArraySize(P); i++)
     {
      if(!P[i].closed) continue;
      double   lots = (P[i].lots > 0) ? P[i].lots : P[i].outLots;
      datetime ot   = (P[i].ot > 0) ? P[i].ot : P[i].ct;
      long     otU  = (long)ot - OffsetFor(ot);
      long     ctU  = (long)P[i].ct - OffsetFor(P[i].ct);
      json += StringFormat("%s{\"login\":%I64d,\"pos\":\"%I64u\",\"symbol\":\"%s\",\"side\":\"%s\",\"lots\":%.2f,\"ot\":%I64d,\"ct\":%I64d,\"op\":%s,\"cp\":%s,\"profit\":%.2f,\"comm\":%.2f,\"swap\":%.2f}",
                           (sent > 0 ? "," : ""), login, P[i].pos, Esc(P[i].sym), (P[i].side == 0 ? "buy" : "sell"), lots, otU, ctU,
                           DoubleToString(P[i].op, 5), DoubleToString(P[i].cp, 5), P[i].profit, P[i].comm, P[i].swap);
      sent++;
     }
   json += "]" + BezaJson() + "}";

   char data[], res[];
   string rh;
   int len = StringToCharArray(json, data, 0, WHOLE_ARRAY, CP_UTF8);
   if(len > 0) ArrayResize(data, len - 1);   // buang null terminator
   string headers = "Content-Type: application/json\r\nX-Sync-Key: " + SyncKey + "\r\n";
   ResetLastError();
   int code = WebRequest("POST", SyncURL, headers, 15000, data, res, rh);
   if(code == -1)
     {
      int e = GetLastError();
      if(e == 4014) Comment("Trading Journal Sync: URL belum dibenarkan.\nTools > Options > Expert Advisors > Allow WebRequest > tambah URL site.");
      else          Comment("Trading Journal Sync: WebRequest error ", e);
      Print("WebRequest gagal, error ", e);
      return false;
     }
   if(code != 200)
     {
      string msg = CharArrayToString(res, 0, WHOLE_ARRAY, CP_UTF8);
      Comment("Trading Journal Sync: server balas ", code, "\n", msg);
      Print("Server balas ", code, ": ", msg);
      return false;
     }
   Comment("Trading Journal Sync ✓ ", TimeToString(TimeLocal(), TIME_MINUTES), "  |  ", sent, " trade dihantar");
   return true;
  }
//+------------------------------------------------------------------+
