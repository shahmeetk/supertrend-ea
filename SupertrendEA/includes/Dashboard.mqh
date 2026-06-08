//+------------------------------------------------------------------+
//|  Dashboard.mqh — Karuna Bullion Chart Overlay & Dashboard        |
//|  SupertrendEA_MT5  v1.0.0                                        |
//+------------------------------------------------------------------+
#ifndef DASHBOARD_MQH
#define DASHBOARD_MQH

#include "Logger.mqh"
#include "Constants.mqh"

enum ENUM_DASHBOARD_CORNER
  {
   DASH_TOP_LEFT     = CORNER_LEFT_UPPER,
   DASH_TOP_RIGHT    = CORNER_RIGHT_UPPER,
   DASH_BOTTOM_LEFT  = CORNER_LEFT_LOWER,
   DASH_BOTTOM_RIGHT = CORNER_RIGHT_LOWER
  };

#define PANEL_ROWS 6
#define OBJ_PREFIX "ST_PANEL_"
#define ARROW_PREFIX "ST_ARR_"
#define TAG_PREFIX   "ST_TAG_"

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
   bool                  m_initialized;
   CLogger              *m_log;

   void EnsureRect(string name, int x, int y, int w, int h, color bgClr, color borderClr)
     {
      if(ObjectFind(0, name) >= 0) return;
      ObjectCreate(0, name, OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
      ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
      ObjectSetInteger(0, name, OBJPROP_XSIZE, w);
      ObjectSetInteger(0, name, OBJPROP_YSIZE, h);
      ObjectSetInteger(0, name, OBJPROP_BGCOLOR, bgClr);
      ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, borderClr);
      ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
      ObjectSetInteger(0, name, OBJPROP_CORNER, m_corner);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
     }

   void EnsureLabel(string name, int x, int y, string text, color clr, string font="Arial", int size=8)
     {
      if(ObjectFind(0, name) < 0)
        {
         ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
         ObjectSetInteger(0, name, OBJPROP_CORNER, m_corner);
         ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
         ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
         ObjectSetInteger(0, name, OBJPROP_FONTSIZE, size);
         ObjectSetString (0, name, OBJPROP_FONT, font);
         ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
         ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
        }
      ObjectSetString(0, name, OBJPROP_TEXT, text);
      ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
     }

   void DeleteByPrefix(string pfx)
     {
      for(int i = ObjectsTotal(0) - 1; i >= 0; i--)
        {
         string name = ObjectName(0, i);
         if(StringFind(name, pfx) == 0)
            ObjectDelete(0, name);
        }
     }

public:
   CDashboard() : m_show(true), m_showArrows(true), m_initialized(false), m_log(NULL) {}

   void Init(bool show, bool showArrows, ENUM_DASHBOARD_CORNER corner,
             color bullColor, color bearColor, color buyArrowColor, color sellArrowColor,
             CLogger *log)
     {
      m_show = show; m_showArrows = showArrows; m_corner = corner;
      m_bullColor = bullColor; m_bearColor = bearColor;
      m_buyArrowColor = buyArrowColor; m_sellArrowColor = sellArrowColor;
      m_log = log;

      if(!m_show) return;

      color bgClr = C'20,20,20';
      color borderClr = clrDimGray;
      
      // Base Panel
      EnsureRect(OBJ_PREFIX+"MAIN_BG", 10, 20, 280, 360, bgClr, borderClr);

      // Section Titles
      EnsureLabel(OBJ_PREFIX+"M_HDR", 20, 30, "KARUNA BULLION EA", clrDeepSkyBlue, "Arial", 12);
      EnsureLabel(OBJ_PREFIX+"LINE1", 20, 50, "-----------------------------", clrDimGray);
      EnsureLabel(OBJ_PREFIX+"LINE2", 20, 160, "-----------------------------", clrDimGray);
      EnsureLabel(OBJ_PREFIX+"LINE3", 20, 290, "----------- TRADE -----------", clrDimGray);

      // Main Panel Labels
      EnsureLabel(OBJ_PREFIX+"L_ACC", 20, 70, "Account :", clrSilver);
      EnsureLabel(OBJ_PREFIX+"L_BRK", 20, 85, "Broker  :", clrSilver);
      EnsureLabel(OBJ_PREFIX+"L_BAL", 20, 105, "Balance :", clrSilver);
      EnsureLabel(OBJ_PREFIX+"L_EQU", 20, 120, "Equity  :", clrSilver);
      EnsureLabel(OBJ_PREFIX+"L_PNL", 20, 135, "Net P&L :", clrSilver);

      EnsureLabel(OBJ_PREFIX+"L_VAL", 20, 175, "Validation:", clrSilver);
      EnsureLabel(OBJ_PREFIX+"L_TND", 20, 195, "Trend   :", clrSilver);
      EnsureLabel(OBJ_PREFIX+"L_POS", 20, 210, "Positions:", clrSilver);
      EnsureLabel(OBJ_PREFIX+"L_LAD", 20, 225, "Next Lad:", clrSilver);
      EnsureLabel(OBJ_PREFIX+"L_LST", 20, 240, "Last Trd:", clrSilver);
      EnsureLabel(OBJ_PREFIX+"L_STT", 20, 265, "Status  :", clrSilver);


      m_initialized = true;
      ChartRedraw();
     }

   void Update(bool eaActive, int trend, int openSide, double pnl,
                double dailyPnl, int tradeCount, int maxTrades,
                double lossPct, double maxLoss, double ddPct, double maxDD,
                bool symbolValid, int openPosCount,
                double nextLadderPrice, string lastTradeStr,
                bool trendConfirmed, double flipPrice, int startOffsetPoints)
     {
      if(!m_show || !m_initialized) return;

      string validationStr = "Valid";
      color validationClr = clrLime;
      if(!symbolValid)
        {
         validationStr = "Symbol Blocked";
         validationClr = clrRed;
        }

      string status = eaActive ? "Active" : "Stopped";
      color statClr = eaActive ? clrLime : clrOrange;
      if(!symbolValid) { status = "Blocked"; statClr = clrRed; }

      string trendStr = (trend == TREND_BULLISH) ? "▲ BULLISH" :
                        (trend == TREND_BEARISH) ? "▼ BEARISH" : "NEUTRAL";
      color trendClr = (trend == TREND_BULLISH) ? m_bullColor : (trend == TREND_BEARISH ? m_bearColor : clrGray);

      if(!trendConfirmed && trend != TREND_NONE)
        {
         trendStr += " (PENDING)";
         trendClr = clrOrange;
        }

      // Update Main Values
      EnsureLabel(OBJ_PREFIX+"V_ACC", 120, 70, IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN)), clrGold);
      EnsureLabel(OBJ_PREFIX+"V_BRK", 120, 85, AccountInfoString(ACCOUNT_COMPANY), clrWhite);
      EnsureLabel(OBJ_PREFIX+"V_BAL", 120, 105, DoubleToString(AccountInfoDouble(ACCOUNT_BALANCE), 2), clrGreen);
      EnsureLabel(OBJ_PREFIX+"V_EQU", 120, 120, DoubleToString(AccountInfoDouble(ACCOUNT_EQUITY), 2), clrLightSkyBlue);
      EnsureLabel(OBJ_PREFIX+"V_PNL", 120, 135, DoubleToString(pnl, 2), pnl < 0 ? clrRed : clrLime);

      EnsureLabel(OBJ_PREFIX+"V_VAL", 120, 175, validationStr, validationClr);
      EnsureLabel(OBJ_PREFIX+"V_TND", 120, 195, trendStr, trendClr);
      EnsureLabel(OBJ_PREFIX+"V_POS", 120, 210, IntegerToString(openPosCount) + " open", clrWhite);
      
      string ladStr = "None";
      color ladClr = clrOrange;
      if(!trendConfirmed && flipPrice > 0 && trend != TREND_NONE)
        {
         double targetPrice = (trend == TREND_BULLISH) 
                              ? flipPrice + startOffsetPoints * _Point 
                              : flipPrice - startOffsetPoints * _Point;
         ladStr = "Conf @ " + DoubleToString(targetPrice, _Digits);
         ladClr = clrYellow;
        }
      else if(nextLadderPrice > 0)
        {
         ladStr = DoubleToString(nextLadderPrice, _Digits);
        }
      EnsureLabel(OBJ_PREFIX+"V_LAD", 120, 225, ladStr, ladClr);
      EnsureLabel(OBJ_PREFIX+"V_LST", 120, 240, lastTradeStr, clrWhite);
      EnsureLabel(OBJ_PREFIX+"V_STT", 120, 265, status, statClr);
      
      // Current Trade Info
      string side = (openSide == SIGNAL_BUY) ? "BULL BASKET" : (openSide == SIGNAL_SELL ? "BEAR BASKET" : "NO BASKET");
      EnsureLabel(OBJ_PREFIX+"T_SYM", 20, 310, _Symbol, clrYellow, "Arial", 9);
      EnsureLabel(OBJ_PREFIX+"T_SID", 90, 310, side, (openSide == SIGNAL_BUY ? clrLime : (openSide == SIGNAL_SELL ? clrRed : clrGray)));
      EnsureLabel(OBJ_PREFIX+"T_PNL", 180, 310, pnl > 0 ? "+"+DoubleToString(pnl,2) : DoubleToString(pnl,2), pnl < 0 ? clrRed : clrLime);

      ChartRedraw();
     }

   //--- Draw signal arrow
   void               DrawArrow(int signal, datetime barTime, double price)
     {
      if(!m_showArrows) return;
      string name = ARROW_PREFIX + IntegerToString((int)barTime) + "_" + IntegerToString(signal);
      if(ObjectFind(0, name) >= 0) return;

      ObjectCreate(0, name, OBJ_ARROW, 0, barTime, price);
      if(signal == SIGNAL_BUY)
        {
         ObjectSetInteger(0, name, OBJPROP_ARROWCODE, 233);
         ObjectSetInteger(0, name, OBJPROP_COLOR, m_buyArrowColor);
         ObjectSetInteger(0, name, OBJPROP_ANCHOR, ANCHOR_TOP);
        }
      else
        {
         ObjectSetInteger(0, name, OBJPROP_ARROWCODE, 234);
         ObjectSetInteger(0, name, OBJPROP_COLOR, m_sellArrowColor);
         ObjectSetInteger(0, name, OBJPROP_ANCHOR, ANCHOR_BOTTOM);
        }
      ObjectSetInteger(0, name, OBJPROP_WIDTH, 2);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
      ChartRedraw();
     }

   //--- Draw Buy/Sell Tag
   void               DrawTag(int signal, datetime barTime, double price)
     {
      if(!m_showArrows) return;
      string name = TAG_PREFIX + IntegerToString((int)barTime) + "_" + IntegerToString(signal);
      if(ObjectFind(0, name) >= 0) return;

      ObjectCreate(0, name, OBJ_TEXT, 0, barTime, price);
      ObjectSetString(0, name, OBJPROP_TEXT, (signal == SIGNAL_BUY ? " [BUY] " : " [SELL] "));
      ObjectSetInteger(0, name, OBJPROP_COLOR, (signal == SIGNAL_BUY ? m_buyArrowColor : m_sellArrowColor));
      ObjectSetInteger(0, name, OBJPROP_FONTSIZE, 8);
      ObjectSetString(0, name, OBJPROP_FONT, "Arial Bold");
      ObjectSetInteger(0, name, OBJPROP_ANCHOR, (signal == SIGNAL_BUY ? ANCHOR_TOP : ANCHOR_BOTTOM));
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
      ChartRedraw();
     }

    void               Deinit()
      {
       DeleteByPrefix(OBJ_PREFIX);
       DeleteByPrefix(ARROW_PREFIX);
       DeleteByPrefix(TAG_PREFIX);
       DeleteByPrefix("ST_LINE_");
       ChartRedraw();
      }

    //--- Draw the Supertrend indicator line on the chart
    void               DrawSupertrendLine(const double &stValues[], const int &trends[], int count)
      {
       if(!m_show) return;

       // Delete existing line segments for this chart
       DeleteByPrefix("ST_LINE_");

       // Connect consecutive points with OBJ_TREND objects
       for(int i = 0; i < count - 1; i++)
         {
          if(stValues[i] == 0.0 || stValues[i+1] == 0.0) continue;

          string name = "ST_LINE_" + IntegerToString(i);
          datetime t1 = iTime(_Symbol, Period(), i);
          datetime t2 = iTime(_Symbol, Period(), i+1);
          double v1 = stValues[i];
          double v2 = stValues[i+1];

          if(t1 == 0 || t2 == 0) continue;

          ObjectCreate(0, name, OBJ_TREND, 0, t2, v2, t1, v1);
          
          color col = (trends[i] == TREND_BULLISH) ? m_bullColor : m_bearColor;
          ObjectSetInteger(0, name, OBJPROP_COLOR, col);
          ObjectSetInteger(0, name, OBJPROP_WIDTH, 2);
          ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT, false);
          ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
          ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
         }
       ChartRedraw();
      }
   };

#endif // DASHBOARD_MQH
