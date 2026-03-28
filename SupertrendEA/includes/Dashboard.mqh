//+------------------------------------------------------------------+
//|  Dashboard.mqh — On-chart info panel and signal arrows           |
//|  SupertrendEA_MT5  v1.0.0                                        |
//|                                                                  |
//|  Panel: created once in Init(), text updated each tick.          |
//|  No object recreation per tick — avoids memory leaks.            |
//|  All objects prefixed "ST_" for clean Deinit() sweep.            |
//+------------------------------------------------------------------+
#ifndef DASHBOARD_MQH
#define DASHBOARD_MQH

#include "Logger.mqh"
#include "Constants.mqh"

//--- Panel corner enum
enum ENUM_DASHBOARD_CORNER
  {
   DASH_TOP_LEFT     = CORNER_LEFT_UPPER,
   DASH_TOP_RIGHT    = CORNER_RIGHT_UPPER,
   DASH_BOTTOM_LEFT  = CORNER_LEFT_LOWER,
   DASH_BOTTOM_RIGHT = CORNER_RIGHT_LOWER
  };

#define PANEL_ROWS 5
#define OBJ_PREFIX "ST_PANEL_"
#define ARROW_PREFIX "ST_ARR_"

//+------------------------------------------------------------------+
//| CDashboard                                                       |
//+------------------------------------------------------------------+
class CDashboard
  {
private:
   bool                  m_show;
   bool                  m_showArrows;
   ENUM_DASHBOARD_CORNER m_corner;
   color                 m_bullColor;
   color                 m_bearColor;
   color                 m_buyArrowColor;
   color                 m_sellArrowColor;
   string                m_rowLabels[PANEL_ROWS];
   int                   m_arrowCount;
   bool                  m_initialized;
   CLogger              *m_log;

   //--- Create or get a label object
   void                  EnsureLabel(const string name, int x, int y,
                                     ENUM_BASE_CORNER corner, int fontSize,
                                     color clr)
     {
      if(ObjectFind(0, name) < 0)
        {
         ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
         ObjectSetInteger(0, name, OBJPROP_CORNER,    corner);
         ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
         ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
         ObjectSetInteger(0, name, OBJPROP_FONTSIZE,  fontSize);
         ObjectSetInteger(0, name, OBJPROP_COLOR,     clr);
         ObjectSetString (0, name, OBJPROP_FONT,      "Courier New");
         ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
         ObjectSetInteger(0, name, OBJPROP_HIDDEN,    true);
        }
      ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
     }

   //--- Set label text
   void                  SetLabel(const string name, const string text)
     {
      ObjectSetString(0, name, OBJPROP_TEXT, text);
     }

   //--- Delete all objects with our prefix
   void                  DeleteByPrefix(const string pfx)
     {
      for(int i = ObjectsTotal(0) - 1; i >= 0; i--)
        {
         string name = ObjectName(0, i);
         if(StringFind(name, pfx) == 0)
            ObjectDelete(0, name);
        }
     }

public:
   CDashboard() : m_show(true), m_showArrows(true), m_arrowCount(0),
                  m_initialized(false), m_log(NULL) {}

   //--- Initialise — call once in OnInit()
   void               Init(bool show, bool showArrows,
                           ENUM_DASHBOARD_CORNER corner,
                           color bullColor, color bearColor,
                           color buyArrowColor, color sellArrowColor,
                           CLogger *log)
     {
      m_show          = show;
      m_showArrows    = showArrows;
      m_corner        = corner;
      m_bullColor     = bullColor;
      m_bearColor     = bearColor;
      m_buyArrowColor = buyArrowColor;
      m_sellArrowColor= sellArrowColor;
      m_log           = log;

      if(!m_show) return;

      //--- Create 5 label rows (x=10, y steps of 18)
      ENUM_BASE_CORNER bc = (ENUM_BASE_CORNER)m_corner;
      for(int r = 0; r < PANEL_ROWS; r++)
        {
         string nm = OBJ_PREFIX + IntegerToString(r);
         EnsureLabel(nm, 10, 10 + r * 20, bc, 9, clrWhite);
        }
      m_initialized = true;
      ChartRedraw();
     }

   //--- Update panel text — call each tick
   void               Update(
      bool eaActive, int trend, double atrVal,
      int openSide, double entryPrice, double pnl,
      double dailyPnl, int tradesCount, int maxTrades,
      double dailyLossPct, double maxDailyLossPct,
      double ddPct, double maxDDPct,
      bool dailyKill, bool ddKill)
     {
      if(!m_show || !m_initialized) return;

      string status  = eaActive ? "● ACTIVE" : "● STOPPED";
      color  statClr = eaActive ? clrLime    : clrRed;

      string trendStr = (trend == TREND_BULLISH) ? "▲ BULLISH" :
                        (trend == TREND_BEARISH) ? "▼ BEARISH" : "— NEUTRAL";
      color  trendClr = (trend == TREND_BULLISH) ? m_bullColor : m_bearColor;

      string sideStr  = (openSide == SIGNAL_BUY)  ? "BUY" :
                        (openSide == SIGNAL_SELL) ? "SELL" : "NONE";
      string pnlStr   = (openSide != SIGNAL_NONE)
                        ? StringFormat("%+.2f", pnl) : "—";

      string killStr  = "";
      if(dailyKill) killStr = " [DAILY KILL]";
      if(ddKill)    killStr = " [DD KILL]";

      //--- Row 0: Header
      ObjectSetString(0, OBJ_PREFIX + "0", OBJPROP_TEXT,
                      StringFormat("SupertrendEA v1.0 | %s %s | %s%s",
                                   _Symbol, EnumToString(Period()),
                                   status, killStr));
      ObjectSetInteger(0, OBJ_PREFIX + "0", OBJPROP_COLOR, statClr);

      //--- Row 1: Trend + ATR
      ObjectSetString(0, OBJ_PREFIX + "1", OBJPROP_TEXT,
                      StringFormat("Trend: %s | ATR: %.5f", trendStr, atrVal));
      ObjectSetInteger(0, OBJ_PREFIX + "1", OBJPROP_COLOR, trendClr);

      //--- Row 2: Open trade
      ObjectSetString(0, OBJ_PREFIX + "2", OBJPROP_TEXT,
                      StringFormat("Open: %s | Entry: %.5f | P&L: %s",
                                   sideStr, entryPrice, pnlStr));

      //--- Row 3: Daily stats
      ObjectSetString(0, OBJ_PREFIX + "3", OBJPROP_TEXT,
                      StringFormat("Today P&L: %+.2f | Trades: %d/%d",
                                   dailyPnl, tradesCount, maxTrades));

      //--- Row 4: Kill levels
      color killClr = (dailyKill || ddKill) ? clrRed : clrGray;
      ObjectSetString(0, OBJ_PREFIX + "4", OBJPROP_TEXT,
                      StringFormat("Daily Loss: %.1f%%/%.1f%% | DD: %.1f%%/%.1f%%",
                                   dailyLossPct, maxDailyLossPct, ddPct, maxDDPct));
      ObjectSetInteger(0, OBJ_PREFIX + "4", OBJPROP_COLOR, killClr);

      ChartRedraw();
     }

   //--- Draw signal arrow — call once per signal
   void               DrawArrow(int signal, datetime barTime, double price)
     {
      if(!m_showArrows) return;
      string name = ARROW_PREFIX + IntegerToString((int)barTime) +
                    "_" + IntegerToString(signal);
      if(ObjectFind(0, name) >= 0) return;  // Already drawn

      ObjectCreate(0, name, OBJ_ARROW, 0, barTime, price);
      if(signal == SIGNAL_BUY)
        {
         ObjectSetInteger(0, name, OBJPROP_ARROWCODE, 233);  // Up arrow
         ObjectSetInteger(0, name, OBJPROP_COLOR, m_buyArrowColor);
         ObjectSetInteger(0, name, OBJPROP_ANCHOR, ANCHOR_TOP);
        }
      else
        {
         ObjectSetInteger(0, name, OBJPROP_ARROWCODE, 234);  // Down arrow
         ObjectSetInteger(0, name, OBJPROP_COLOR, m_sellArrowColor);
         ObjectSetInteger(0, name, OBJPROP_ANCHOR, ANCHOR_BOTTOM);
        }
      ObjectSetInteger(0, name, OBJPROP_WIDTH, 2);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
      m_arrowCount++;
      ChartRedraw();
     }

   //--- Toggle visibility without EA restart
   void               SetVisible(bool show)
     {
      m_show = show;
      if(!show)
        {
         for(int r = 0; r < PANEL_ROWS; r++)
            ObjectSetString(0, OBJ_PREFIX + IntegerToString(r),
                            OBJPROP_TEXT, "");
        }
      ChartRedraw();
     }

   //--- Clean up all chart objects on Deinit
   void               Deinit()
     {
      DeleteByPrefix(OBJ_PREFIX);
      DeleteByPrefix(ARROW_PREFIX);
      ChartRedraw();
     }
  };

#endif // DASHBOARD_MQH
