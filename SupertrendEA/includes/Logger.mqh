//+------------------------------------------------------------------+
//|  Logger.mqh — Structured journal logging with severity levels    |
//|  SupertrendEA_MT5  v1.0.0                                        |
//|  Outputs: [LEVEL][HH:MM:SS][Function]: Message | K=V pairs       |
//+------------------------------------------------------------------+
#ifndef LOGGER_MQH
#define LOGGER_MQH

enum ENUM_LOG_LEVEL
  {
   LOG_NONE       = 0,  // No logging
   LOG_ERROR_ONLY = 1,  // Errors only
   LOG_ALL        = 2   // INFO + WARN + ERROR
  };

//+------------------------------------------------------------------+
//| CLogger — singleton-style structured logger                      |
//+------------------------------------------------------------------+
class CLogger
  {
private:
   ENUM_LOG_LEVEL    m_level;
   string            m_prefix;

   //--- Format a single log line
   string            Format(const string level, const string func, const string msg)
     {
      MqlDateTime dt;
      TimeToStruct(TimeCurrent(), dt);
      return StringFormat("[%s][%02d:%02d:%02d][%s]: %s",
                          level, dt.hour, dt.min, dt.sec, func, msg);
     }

public:
   //--- Initialise with desired level; call once in OnInit()
   void              Init(ENUM_LOG_LEVEL level, const string eaPrefix = "SupertrendEA")
     {
      m_level  = level;
      m_prefix = eaPrefix;
     }

   //--- INFO — normal operational events
   void              Info(const string func, const string msg)
     {
      if(m_level >= LOG_ALL)
         Print(Format("INFO", func, msg));
     }

   //--- WARN — parameter clamp, filter block, non-fatal anomaly
   void              Warn(const string func, const string msg)
     {
      if(m_level >= LOG_ALL)
         Print(Format("WARN", func, msg));
     }

   //--- ERROR — order failure, handle invalid, critical fault
   void              Error(const string func, const string msg)
     {
      if(m_level >= LOG_ERROR_ONLY)
         Print(Format("ERR ", func, msg));
     }

   //--- Convenience: log a key=value pair inline
   void              InfoKV(const string func, const string msg,
                            const string key, const string val)
     {
      if(m_level >= LOG_ALL)
         Print(Format("INFO", func, msg + " | " + key + "=" + val));
     }

   //--- Convenience: log two key=value pairs
   void              InfoKV2(const string func, const string msg,
                             const string k1, const string v1,
                             const string k2, const string v2)
     {
      if(m_level >= LOG_ALL)
         Print(Format("INFO", func, msg +
                      " | " + k1 + "=" + v1 +
                      " | " + k2 + "=" + v2));
     }
  };

#endif // LOGGER_MQH
