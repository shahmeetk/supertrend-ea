//+------------------------------------------------------------------+
//|  SessionFilter.mqh — Time/session/day-of-week gate logic         |
//|  SupertrendEA_MT5  v1.0.0                                        |
//|                                                                  |
//|  Sessions use broker server time (UTC-based).                    |
//|  Multiple sessions active = union of windows is allowed.         |
//|  Custom window overrides all session settings when enabled.      |
//|  Sydney session wraps midnight and is handled correctly.         |
//+------------------------------------------------------------------+
#ifndef SESSION_FILTER_MQH
#define SESSION_FILTER_MQH

#include "Logger.mqh"

//+------------------------------------------------------------------+
//| CSessionFilter                                                   |
//+------------------------------------------------------------------+
class CSessionFilter
  {
private:
   //--- Session enables
   bool              m_london;
   bool              m_newYork;
   bool              m_tokyo;
   bool              m_sydney;

   //--- Custom window
   bool              m_useCustom;
   int               m_custStartH, m_custStartM;
   int               m_custEndH,   m_custEndM;

   //--- Day-of-week (0=Sunday, 1=Mon … 5=Fri, 6=Sat)
   bool              m_tradeDays[7];

   CLogger          *m_log;

   //--- Convert HH:MM to total minutes from midnight
   int               ToMinutes(int h, int m) { return h * 60 + m; }

   //--- Is server-time 'nowMin' within [startMin, endMin)?
   //--- Handles wrap-around (end < start means crosses midnight)
   bool              InWindow(int nowMin, int startMin, int endMin)
     {
      if(startMin <= endMin)
         return (nowMin >= startMin && nowMin < endMin);
      else
         return (nowMin >= startMin || nowMin < endMin);  // crosses midnight
     }

public:
   CSessionFilter() : m_log(NULL) {}

   //--- Initialise — call in OnInit()
   void              Init(
      bool london, bool newYork, bool tokyo, bool sydney,
      bool useCustom, int custSH, int custSM, int custEH, int custEM,
      bool mon, bool tue, bool wed, bool thu, bool fri,
      CLogger *log)
     {
      m_log      = log;
      m_london   = london;
      m_newYork  = newYork;
      m_tokyo    = tokyo;
      m_sydney   = sydney;
      m_useCustom  = useCustom;
      m_custStartH = custSH; m_custStartM = custSM;
      m_custEndH   = custEH; m_custEndM   = custEM;

      //--- Map weekday bools (index = DayOfWeek(), 0=Sun)
      m_tradeDays[0] = false;  // Sunday — markets closed
      m_tradeDays[1] = mon;
      m_tradeDays[2] = tue;
      m_tradeDays[3] = wed;
      m_tradeDays[4] = thu;
      m_tradeDays[5] = fri;
      m_tradeDays[6] = false;  // Saturday — markets closed

      if(m_log != NULL)
         m_log.Info(__FUNCTION__, "SessionFilter initialised | custom=" +
                    (string)m_useCustom + " | london=" + (string)m_london +
                    " | NY=" + (string)m_newYork);
     }

   //--- Returns true if trading is allowed at current server time
   bool              IsTradingAllowed()
     {
      MqlDateTime dt;
      TimeToStruct(TimeCurrent(), dt);

      //--- Day-of-week check
      if(!m_tradeDays[dt.day_of_week])
        {
         if(m_log != NULL)
            m_log.Warn(__FUNCTION__, "Trading blocked: day-of-week filter | dow=" +
                       IntegerToString(dt.day_of_week));
         return false;
        }

      int nowMin = ToMinutes(dt.hour, dt.min);

      //--- Custom window overrides all sessions
      if(m_useCustom)
        {
         int s = ToMinutes(m_custStartH, m_custStartM);
         int e = ToMinutes(m_custEndH,   m_custEndM);
         if(!InWindow(nowMin, s, e))
           {
            if(m_log != NULL)
               m_log.Warn(__FUNCTION__, "Custom time window blocked | now=" +
                          IntegerToString(dt.hour) + ":" +
                          StringFormat("%02d", dt.min));
            return false;
           }
         return true;
        }

      //--- No sessions configured — allow all
      if(!m_london && !m_newYork && !m_tokyo && !m_sydney) return true;

      //--- Check union of enabled sessions
      //--- London:   08:00 – 17:00 UTC
      //--- New York: 13:00 – 22:00 UTC
      //--- Tokyo:    00:00 – 09:00 UTC
      //--- Sydney:   22:00 – 07:00 UTC (crosses midnight)
      bool allowed = false;
      if(m_london  && InWindow(nowMin, ToMinutes(8,0),  ToMinutes(17,0))) allowed = true;
      if(m_newYork && InWindow(nowMin, ToMinutes(13,0), ToMinutes(22,0))) allowed = true;
      if(m_tokyo   && InWindow(nowMin, ToMinutes(0,0),  ToMinutes(9,0)))  allowed = true;
      if(m_sydney  && InWindow(nowMin, ToMinutes(22,0), ToMinutes(7,0)))  allowed = true;

      if(!allowed && m_log != NULL)
         m_log.Warn(__FUNCTION__, "Session filter blocked | serverTime=" +
                    IntegerToString(dt.hour) + ":" + StringFormat("%02d", dt.min));
      return allowed;
     }
  };

#endif // SESSION_FILTER_MQH
