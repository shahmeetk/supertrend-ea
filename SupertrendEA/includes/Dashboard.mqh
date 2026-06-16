//+------------------------------------------------------------------+
//|                                                    Dashboard.mqh |
//|                                                        Meet Shah |
//|                                      https://www.metatrader5.com |
//+------------------------------------------------------------------+
#property copyright "Meet Shah"
#property link      "https://www.metatrader5.com"
#property version   "1.00"

#include "Constants.mqh"

//+------------------------------------------------------------------+
//| CDashboard class                                                 |
//+------------------------------------------------------------------+
class CDashboard
  {
private:
   bool              m_enabled;
   ENUM_BASE_CORNER  m_corner;
   color             m_theme_color;
   bool              m_auto_theme;
   string            m_prefix;
   
   bool              m_show_trend;
   bool              m_show_st_value;
   bool              m_show_next_entry;
   bool              m_show_ladder;
   bool              m_show_pnl;
   bool              m_show_atr;
   bool              m_show_spread;
   
   color             m_bg_color;
   color             m_text_color;
   color             m_border_color;
   
   void              CreateLabel(string name, string text, int x, int y, int size, color clr, ENUM_ANCHOR_POINT anchor);
   void              CreateRect(string name, int x, int y, int w, int h, color bg, color border);
   void              CreateDivider(string name, int x, int y, int w, color border);
   
public:
                     CDashboard(bool enable, ENUM_BASE_CORNER corner, color theme, bool auto_theme,
                                bool show_trend, bool show_st, bool show_next, bool show_lad,
                                bool show_pnl, bool show_atr, bool show_spread, string prefix);
                    ~CDashboard();
                    
   void              Init();
   void              Update(ENUM_TREND_DIRECTION trend, double st_value, double trend_start_price,
                            double atr, int spread, int lad_count, int max_lad, double basket_pnl, 
                            int pos_count, double total_vol, double avg_price, double equity);
   void              CleanUp();
  };

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CDashboard::CDashboard(bool enable, ENUM_BASE_CORNER corner, color theme, bool auto_theme,
                       bool show_trend, bool show_st, bool show_next, bool show_lad,
                       bool show_pnl, bool show_atr, bool show_spread, string prefix)
  {
   m_enabled = enable;
   m_corner = corner;
   m_theme_color = theme;
   m_auto_theme = auto_theme;
   
   m_show_trend = show_trend;
   m_show_st_value = show_st;
   m_show_next_entry = show_next;
   m_show_ladder = show_lad;
   m_show_pnl = show_pnl;
   m_show_atr = show_atr;
   m_show_spread = show_spread;
   m_prefix = prefix;
  }

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CDashboard::~CDashboard()
  {
   CleanUp();
  }

//+------------------------------------------------------------------+
//| Init Base Colors and Background                                  |
//+------------------------------------------------------------------+
void CDashboard::Init()
  {
   if(!m_enabled) return;
   
   color chart_bg = (color)ChartGetInteger(0, CHART_COLOR_BACKGROUND);
   if(m_auto_theme)
     {
      // simple luminance check
      int r = (chart_bg & 0xFF);
      int g = ((chart_bg >> 8) & 0xFF);
      int b = ((chart_bg >> 16) & 0xFF);
      double lum = 0.299*r + 0.587*g + 0.114*b;
      if(lum > 128)
        {
         m_bg_color = clrWhiteSmoke;
         m_text_color = clrBlack;
         m_border_color = clrDarkGray;
        }
      else
        {
         m_bg_color = clrBlack;
         m_text_color = clrWhite;
         m_border_color = clrGray;
        }
     }
   else
     {
      m_bg_color = clrBlack;
      m_text_color = clrWhite;
      m_border_color = m_theme_color;
     }
  }

//+------------------------------------------------------------------+
//| Update UI elements                                               |
//+------------------------------------------------------------------+
void CDashboard::Update(ENUM_TREND_DIRECTION trend, double st_value, double trend_start_price,
                        double atr, int spread, int lad_count, int max_lad, double basket_pnl, 
                        int pos_count, double total_vol, double avg_price, double equity)
  {
   if(!m_enabled) return;
   
   int basex = 20;
   int basey = 30;
   
   ENUM_BASE_CORNER corner = m_corner;
   if(m_corner == CORNER_RIGHT_UPPER) { basex = 340; }
   if(m_corner == CORNER_LEFT_LOWER)  { basey = 380; }
   if(m_corner == CORNER_RIGHT_LOWER) { basex = 340; basey = 380; }
   
   // Background - taller to accommodate proper spacing
   CreateRect("bg", basex-10, basey-10, 340, 340, m_bg_color, m_border_color);
   
   // ─── Title ───
   CreateLabel("title1", "Karuna Boolean", basex, basey, 11, m_theme_color, ANCHOR_LEFT_UPPER);
   CreateLabel("title2", "Supertrend EA", basex, basey+18, 11, m_theme_color, ANCHOR_LEFT_UPPER);
   CreateDivider("div1", basex, basey+36, 300, m_border_color);
   
   int y = basey + 46;
   
   // ─── 1. Trend Direction (color-coded) ───
   string tr_str = "── FLAT ──";
   color tr_clr = m_text_color;
   if(trend == TREND_BULLISH) { tr_str = "▲▲ BULLISH ▲▲"; tr_clr = clrLime; }
   else if(trend == TREND_BEARISH) { tr_str = "▼▼ BEARISH ▼▼"; tr_clr = clrRed; }
   CreateLabel("trend", "TREND       : " + tr_str, basex, y, 10, tr_clr, ANCHOR_LEFT_UPPER);
   y += 22;
   
   // ─── 2. Trend Start Price ───
   string start_price_str = (trend_start_price > 0) ? DoubleToString(trend_start_price, _Digits) : "N/A";
   CreateLabel("trend_start", "ENTRY VALUE : " + start_price_str, basex, y, 9, m_text_color, ANCHOR_LEFT_UPPER);
   y += 20;
   
   // ─── 3. Next Trend Change Value (ST line) ───
   CreateLabel("st", "CHANGE LEVEL: " + DoubleToString(st_value, _Digits), basex, y, 9, clrOrange, ANCHOR_LEFT_UPPER);
   y += 20;
   
   // ─── Divider ───
   CreateDivider("div2", basex, y+6, 300, m_border_color);
   y += 16;
   
   // ─── 4. Trade Quantities & Volume ───
   string type_str = (trend == TREND_BULLISH) ? "BUY" : (trend == TREND_BEARISH) ? "SELL" : "NONE";
   color type_clr = (trend == TREND_BULLISH) ? clrLime : (trend == TREND_BEARISH) ? clrRed : m_text_color;
   CreateLabel("qty", StringFormat("TRADE QTY   : %d / %d  [%s]", pos_count, max_lad, type_str), basex, y, 9, type_clr, ANCHOR_LEFT_UPPER);
   y += 20;
   
   CreateLabel("vol", StringFormat("TOTAL LOT   : %.2f", total_vol), basex, y, 9, m_text_color, ANCHOR_LEFT_UPPER);
   y += 20;
   
   CreateLabel("avg_price", "AVG PRICE   : " + DoubleToString(avg_price, _Digits), basex, y, 9, m_text_color, ANCHOR_LEFT_UPPER);
   y += 20;
   
   // ─── Divider ───
   CreateDivider("div3", basex, y+6, 300, m_border_color);
   y += 16;
   
   // ─── 5. Open P&L & Equity ───
   color pnl_clr = (basket_pnl > 0) ? clrLime : (basket_pnl < 0) ? clrRed : m_text_color;
   string pnl_symbol = (basket_pnl >= 0) ? "+" : "";
   CreateLabel("pnl", StringFormat("CURRENT P&L : %s$%.2f", pnl_symbol, basket_pnl), basex, y, 10, pnl_clr, ANCHOR_LEFT_UPPER);
   y += 22;
   
   CreateLabel("eq", StringFormat("EQUITY      : $%.2f", equity), basex, y, 9, m_text_color, ANCHOR_LEFT_UPPER);
   y += 20;
   
   // ─── Divider ───
   CreateDivider("div4", basex, y+6, 300, m_border_color);
   y += 16;
   
   // ─── 6. ATR & Spread (footer info) ───
   CreateLabel("atr_info", StringFormat("ATR: %.5f", atr), basex, y, 8, clrDarkGray, ANCHOR_LEFT_UPPER);
   CreateLabel("spread_info", StringFormat("SPREAD: %d pts", spread), basex + 180, y, 8, clrDarkGray, ANCHOR_LEFT_UPPER);
    
   // Apply corner to all labels
   long obj_count = ObjectsTotal(0, 0, OBJ_LABEL);
   for(int i=0; i<obj_count; i++)
     {
      string name = ObjectName(0, i, 0, OBJ_LABEL);
      if(StringFind(name, m_prefix) == 0)
         ObjectSetInteger(0, name, OBJPROP_CORNER, corner);
     }
   obj_count = ObjectsTotal(0, 0, OBJ_RECTANGLE_LABEL);
   for(int i=0; i<obj_count; i++)
     {
      string name = ObjectName(0, i, 0, OBJ_RECTANGLE_LABEL);
      if(StringFind(name, m_prefix) == 0)
         ObjectSetInteger(0, name, OBJPROP_CORNER, corner);
     }
  }

//+------------------------------------------------------------------+
//| Create Label Helper                                              |
//+------------------------------------------------------------------+
void CDashboard::CreateLabel(string name, string text, int x, int y, int size, color clr, ENUM_ANCHOR_POINT anchor)
  {
   string full_name = m_prefix + name;
   if(ObjectFind(0, full_name) < 0)
     {
      ObjectCreate(0, full_name, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, full_name, OBJPROP_FONTSIZE, size);
      ObjectSetString(0, full_name, OBJPROP_FONT, "Consolas");
      ObjectSetInteger(0, full_name, OBJPROP_ANCHOR, anchor);
     }
   ObjectSetString(0, full_name, OBJPROP_TEXT, text);
   ObjectSetInteger(0, full_name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, full_name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, full_name, OBJPROP_COLOR, clr);
  }

//+------------------------------------------------------------------+
//| Create Rect Helper                                               |
//+------------------------------------------------------------------+
void CDashboard::CreateRect(string name, int x, int y, int w, int h, color bg, color border)
  {
   string full_name = m_prefix + name;
   if(ObjectFind(0, full_name) < 0)
     {
      ObjectCreate(0, full_name, OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, full_name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
     }
   ObjectSetInteger(0, full_name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, full_name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, full_name, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, full_name, OBJPROP_YSIZE, h);
   ObjectSetInteger(0, full_name, OBJPROP_BGCOLOR, bg);
   ObjectSetInteger(0, full_name, OBJPROP_COLOR, border);
  }

//+------------------------------------------------------------------+
//| Create Divider Helper                                            |
//+------------------------------------------------------------------+
void CDashboard::CreateDivider(string name, int x, int y, int w, color border)
  {
   string full_name = m_prefix + name;
   if(ObjectFind(0, full_name) < 0)
     {
      ObjectCreate(0, full_name, OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, full_name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
     }
   ObjectSetInteger(0, full_name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, full_name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, full_name, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, full_name, OBJPROP_YSIZE, 1);
   ObjectSetInteger(0, full_name, OBJPROP_BGCOLOR, border);
   ObjectSetInteger(0, full_name, OBJPROP_COLOR, border);
  }

//+------------------------------------------------------------------+
//| CleanUp                                                          |
//+------------------------------------------------------------------+
void CDashboard::CleanUp()
  {
   ObjectsDeleteAll(0, m_prefix);
  }
//+------------------------------------------------------------------+
