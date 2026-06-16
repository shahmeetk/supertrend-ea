//+------------------------------------------------------------------+
//|                                                       Logger.mqh |
//|                                                        Meet Shah |
//|                                      https://www.metatrader5.com |
//+------------------------------------------------------------------+
#property copyright "Meet Shah"
#property link      "https://www.metatrader5.com"
#property version   "1.00"

//+------------------------------------------------------------------+
//| CLogger class                                                    |
//+------------------------------------------------------------------+
class CLogger
  {
private:
   string            m_ea_name;
   bool              m_debug_enabled;

public:
                     CLogger(string ea_name = "SupertrendEA", bool debug_enabled = true);
                    ~CLogger();

   void              Info(string message);
   void              Error(string message);
   void              Debug(string message);
   void              AlertMsg(string message);
  };
//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CLogger::CLogger(string ea_name="SupertrendEA", bool debug_enabled=true)
  {
   m_ea_name = ea_name;
   m_debug_enabled = debug_enabled;
  }
//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CLogger::~CLogger()
  {
  }
//+------------------------------------------------------------------+
//| Log Info                                                         |
//+------------------------------------------------------------------+
void CLogger::Info(string message)
  {
   PrintFormat("[%s][INFO] %s", m_ea_name, message);
  }
//+------------------------------------------------------------------+
//| Log Error                                                        |
//+------------------------------------------------------------------+
void CLogger::Error(string message)
  {
   PrintFormat("[%s][ERROR] %s", m_ea_name, message);
  }
//+------------------------------------------------------------------+
//| Log Debug                                                        |
//+------------------------------------------------------------------+
void CLogger::Debug(string message)
  {
   if(m_debug_enabled)
      PrintFormat("[%s][DEBUG] %s", m_ea_name, message);
  }
//+------------------------------------------------------------------+
//| Alert Message                                                    |
//+------------------------------------------------------------------+
void CLogger::AlertMsg(string message)
  {
   string full_msg = StringFormat("[%s] %s", m_ea_name, message);
   Alert(full_msg);
   PrintFormat("[%s][ALERT] %s", m_ea_name, message);
  }
//+------------------------------------------------------------------+
