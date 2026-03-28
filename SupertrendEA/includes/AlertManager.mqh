//+------------------------------------------------------------------+
//|  AlertManager.mqh — Unified alert dispatcher                     |
//|  SupertrendEA_MT5  v1.0.0                                        |
//|                                                                  |
//|  Supports: chart popup, push notification, email, sound.         |
//|  Anti-spam: each alert fires once per unique bar+signal pair.    |
//+------------------------------------------------------------------+
#ifndef ALERT_MANAGER_MQH
#define ALERT_MANAGER_MQH

#include "Logger.mqh"
#include "Constants.mqh"

//+------------------------------------------------------------------+
//| CAlertManager                                                    |
//+------------------------------------------------------------------+
class CAlertManager
  {
private:
   bool              m_alertChart;
   bool              m_alertPush;
   bool              m_alertEmail;
   bool              m_alertSound;
   bool              m_alertKill;

   //--- Anti-spam state
   datetime          m_lastSignalBar;
   int               m_lastSignalType;
   datetime          m_lastKillBar;

   CLogger          *m_log;

   //--- Format signal alert message
   string            FormatSignalMsg(int signal, double price, double atr)
     {
      string dir = (signal == SIGNAL_BUY) ? "BUY" : "SELL";
      return StringFormat(
               "[EA] SupertrendEA — %s %s %s Signal @ %.5f | ATR:%.5f",
               _Symbol,
               EnumToString(Period()),
               dir, price, atr);
     }

public:
   CAlertManager() : m_lastSignalBar(0), m_lastSignalType(SIGNAL_NONE),
                     m_lastKillBar(0), m_log(NULL) {}

   //--- Initialise
   void              Init(bool chart, bool push, bool email, bool sound,
                          bool kill, CLogger *log)
     {
      m_alertChart = chart;
      m_alertPush  = push;
      m_alertEmail = email;
      m_alertSound = sound;
      m_alertKill  = kill;
      m_log        = log;
     }

   //--- Send signal alert — deduplicated per bar + direction
   void              SendSignalAlert(int signal, double price, double atr)
     {
      datetime barTime = iTime(_Symbol, PERIOD_CURRENT, 1);
      //--- Skip if same bar + same signal already alerted
      if(barTime == m_lastSignalBar && signal == m_lastSignalType) return;
      m_lastSignalBar  = barTime;
      m_lastSignalType = signal;

      string msg = FormatSignalMsg(signal, price, atr);

      if(m_alertChart) Alert(msg);
      if(m_alertPush)  SendNotification(msg);
      if(m_alertEmail) SendMail("SupertrendEA Signal Alert", msg);
      if(m_alertSound) PlaySound("alert.wav");

      if(m_log != NULL)
         m_log.Info(__FUNCTION__, "Alert sent | " + msg);
     }

   //--- Send kill switch alert — deduplicated per bar
   void              SendKillSwitchAlert(const string reason)
     {
      if(!m_alertKill) return;
      datetime barTime = iTime(_Symbol, PERIOD_CURRENT, 0);
      if(barTime == m_lastKillBar) return;
      m_lastKillBar = barTime;

      string msg = "[EA] SupertrendEA KILL SWITCH — " + _Symbol + " | " + reason;
      Alert(msg);
      if(m_alertPush) SendNotification(msg);
      if(m_log != NULL) m_log.Error(__FUNCTION__, msg);
     }
  };

#endif // ALERT_MANAGER_MQH
