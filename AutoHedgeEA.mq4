// ------------------------------------------------------------------
//| AutoHedgeEA.mq4                                                  |
//| Expert advisor basado en las especificaciones de "robot mara"   |
//| Implementa cobertura por ciclos, programación horaria, alertas, |
//| GPO y TSC simplificados.                                        |
// ------------------------------------------------------------------
#property strict
#property copyright "OpenAI"
#property version   "1.0"
#property description "Robot de cobertura multi-funcional inspirado en el manual de WT"

//--- Enumeraciones y constantes
enum LogMode
  {
   LOG_NONE=0,
   LOG_TRADER=1,
   LOG_WT=2
  };

enum AlertModeFlags
  {
   ALERT_NONE =0,
   ALERT_SOUND=1,
   ALERT_EMAIL=2,
   ALERT_PUSH =4,
   ALERT_ALL  =7
  };

enum CalculoVolumen
  {
   CALC_IMPORTE_OBJETIVO=1,
   CALC_PORCENTAJE=2,
   CALC_PRIMER_LOTE=3,
   CALC_IMPORTES_TOTALES=4 // Se interpreta como importe objetivo avanzado
  };

enum TipoOrden
  {
   TIPO_SELL=0,
   TIPO_BUY=1
  };

enum TSCTipo
  {
   TSC_OFF=0,
   TSC_NORMAL=1,
   TSC_SUPER=2
  };

//--- Parámetros principales siguiendo el formato solicitado
input int      CREATED_BY=0;
input int      cornerAdvertising=3;
input string   separator_00="g2e1BoCK8pLmG4F93b";
input int      generateLOG=LOG_NONE;
input string   separador_LOG="------------------------------------------------------------------------";
input int      typeAlerts=ALERT_ALL;
input string   separador_alert="------------------------------------------------------------------------";
input int      currencyAccount=1;          // 1=EUR,2=USD, etc (tabla interna simplificada)
input double   lotCommission=7.0;
input string   separador_DIVISA_CUENTA="------------------------------------------------------------------------";
input bool     forexChart=true;
input double   LotValue_per_PIP=0.0;
input int      roundingVolume=0;           // 0 sin redondeo, 1 a 1 decimal, 2 a enteros
input string   separador_GRAFICO_FOREX="------------------------------------------------------------------------";
input int      posicionPanelInformacion=1; // 0 derecha, 1 izquierda
input int      tamanioTexto=8;
input int      ticsDeslizamiento=10;
input int      ticsTakeProfit=300;
input int      ticsDistanciaOrdenes=100;
input int      stopLoss_Seguridad=10;
input int      noIniCiclo_si_OrdenAbierta=0; // 0 ignorar,1 mismo simbolo,2 cualquier simbolo
input int      ticsAdicionalesBreakEven=0;
input string   _separador_02="<<<<<<<<<<<<<<<< RANGO TEMPORAL EJECUCIÓN CICLOS >>>>>>>>>>>>>>>>";
input bool     rangoTemporal_activo=false;
input int      inicioRango_horaVela=8;
input int      finRango_horaVela=23;
input string   rangoDiasSemana="L#M#X#J#V";
input string   _separador_03="<<<<<<<<<<<<<<< CÁLCULO IMPORTE OBJETIVO POR CICLO >>>>>>>>>>>>>>>";
input int      tipoCalculoVolumen=CALC_IMPORTES_TOTALES;
input double   valorCalculoVolumen=0.1;
input string   _separador_04="<<<<<<<<<<<<<< NÚMERO MÁXIMO DE ÓRDENES POR CICLO >>>>>>>>>>>>>>";
input int      numMaxOrdenesCiclo=0; // 0 = sin límite
input string   _separador_05="<<<<<<<<<<<<<<<<<<<<<<<<<<<< ALERTAS >>>>>>>>>>>>>>>>>>>>>>>>>>>>";
input bool     alertaInicioCiclo=false;
input bool     alertaFinCiclo=false;
input string   _separador_06="<<<<<<<<<<<<<<<<<<<< CIERRE CICLO SEGÚN PROFIT >>>>>>>>>>>>>>>>>>";
input int      numOrdenCierreCicloProfit=0;
input double   valorProfitCierreCiclo=0.0;
input string   _separador_07="<<<<<<<<<<<<<<<<<< REINICIO AUTOMÁTICO DE CICLO >>>>>>>>>>>>>>>>>";
input bool     reinicioAutomaticoCiclo=false;
input string   _separador_08="<<<<<<<<<<<<< PROGRAMACIÓN 1 DE INICIO DE CICLO >>>>>>>>>>>>>";
input bool     inicio1Ciclo_activo=false;
input int      inicio1Ciclo_horaVela=9;
input int      inicio1Ciclo_minutoVela=0;
input int      inicio1Ciclo_OrdenTipo=TIPO_BUY;
input string   _separador_09="<<<<<<<<<<<<< PROGRAMACIÓN 2 DE INICIO DE CICLO >>>>>>>>>>>>>";
input bool     inicio2Ciclo_activo=false;
input int      inicio2Ciclo_horaVela=14;
input int      inicio2Ciclo_minutoVela=0;
input int      inicio2Ciclo_OrdenTipo=TIPO_BUY;
input string   _separador_10="<<<<<<<<<<<<<<<<<< GESTIÓN PRIMERA ORDEN (GPO) >>>>>>>>>>>>>>>>>";
input bool     GPO_activa=false;
input int      GPO_ticsBreakEven=0;
input int      GPO_ticsTrailingStop=0;
input bool     GPO_reinicioCiclo=false;
input int      GPO_ordenTipoReinicioCiclo=TIPO_SELL;
input string   _separador_11="<<<<<<<<<<<<<<<<<< LINEAS LH / LT >>>>>>>>>>>>>>>>>";
input bool     borrar_LH_LT_Alcanzada=true;
input string   _separador_12="<<<<<<<<<<<<<<<<<< TRAILING STOP CICLO (TSC) >>>>>>>>>>>>>>>>>";
input int      TSC_activo=TSC_OFF;
input int      TSC_ticsTrailingStop=100;
input bool     TSC_reinicioCiclo=false;
input int      TSC_ordenTipoReinicioCiclo=TIPO_SELL;
input string   _separador_13="<<<<<<<<<<<<<<<<<<<<< LOTAJES ORDENES >>>>>>>>>>>>>>>>>>>>";
input string   lotajesOrdenes=""; // Formato: 0.1#0.2#0.3

//--- constantes internas
int            magicNumber=972654;
bool           cicloIniciado=false;
int            ordenInicialTipo=OP_BUY;
double         ordenesLotajes[32];
int            ordenesEnCiclo=0;
string         logFileName="";
int            logHandle=INVALID_HANDLE;

// ------------------------------------------------------------------
//| Funciones utilitarias                                            |
// ------------------------------------------------------------------
int DayOfWeekFromLetter(string letter)
  {
   if(letter=="L") return(1);
   if(letter=="M") return(2);
   if(letter=="X") return(3);
   if(letter=="J") return(4);
   if(letter=="V") return(5);
   if(letter=="S") return(6);
   if(letter=="D") return(0);
   return(-1);
  }

bool DiaPermitido()
  {
   if(!rangoTemporal_activo)
      return(true);

   string parts[];
   int cnt=StringSplit(rangoDiasSemana,'#',parts);
   for(int i=0;i<cnt;i++)
     {
      int dw=DayOfWeekFromLetter(parts[i]);
      if(dw==-1) continue;
      if(dw==DayOfWeek())
         return(true);
     }
   return(false);
  }

bool HoraPermitida()
  {
   if(!rangoTemporal_activo)
      return(true);

   int hora=TimeHour(TimeCurrent());
   return(hora>=inicioRango_horaVela && hora<=finRango_horaVela);
  }

void WriteLog(string text)
  {
   if(generateLOG==LOG_NONE)
      return;
   if(logHandle==INVALID_HANDLE)
     {
      logFileName=StringFormat("Logs/%s_%s.log",Symbol(),TimeToStr(TimeLocal(),TIME_DATE|TIME_MINUTES));
      logHandle=FileOpen(logFileName,FILE_TXT|FILE_WRITE|FILE_READ|FILE_COMMON|FILE_SHARE_READ|FILE_SHARE_WRITE);
      if(logHandle==INVALID_HANDLE)
         return;
      FileSeek(logHandle,0,SEEK_END);
     }
   string line=TimeToStr(TimeLocal(),TIME_DATE|TIME_SECONDS)+" - "+text;
   FileWrite(logHandle,line);
  }

void CerrarLog()
  {
   if(logHandle!=INVALID_HANDLE)
     {
      FileClose(logHandle);
      logHandle=INVALID_HANDLE;
     }
  }

void LanzarAlerta(string msg)
  {
   if(typeAlerts==ALERT_NONE)
      return;
   if((typeAlerts & ALERT_SOUND)!=0) Alert(msg);
   if((typeAlerts & ALERT_EMAIL)!=0) SendMail("AutoHedgeEA",msg);
   if((typeAlerts & ALERT_PUSH)!=0) SendNotification(msg);
  }

//--- cálculo de lotes
int DecimalesRedondeo()
  {
   if(roundingVolume<=0) return(-1);
   if(roundingVolume==1) return(1);
   return(0);
  }

double RoundVolume(double lot)
  {
   int dec=DecimalesRedondeo();
   if(dec==-1) return(NormalizeDouble(lot,2));
   if(dec==1) return(NormalizeDouble(MathCeil(lot*10.0)/10.0,1));
   return(MathCeil(lot));
  }

double PipValuePerLot()
  {
   if(forexChart)
      return(MarketInfo(Symbol(),MODE_TICKVALUE));
   return(LotValue_per_PIP);
  }

double CalcularPrimerLote()
  {
   double lotStep=MarketInfo(Symbol(),MODE_LOTSTEP);
   double minLot=MarketInfo(Symbol(),MODE_MINLOT);
   double baseLot=valorCalculoVolumen;

   switch(tipoCalculoVolumen)
     {
      case CALC_IMPORTE_OBJETIVO:
      case CALC_IMPORTES_TOTALES:
         // lotaje = importe objetivo / (ticsTakeProfit * valor pip)
         baseLot = valorCalculoVolumen/(ticsTakeProfit*Point*PipValuePerLot());
         break;
      case CALC_PORCENTAJE:
         baseLot = (AccountBalance()*valorCalculoVolumen/100.0)/(ticsTakeProfit*Point*PipValuePerLot());
         break;
      case CALC_PRIMER_LOTE:
      default:
         baseLot = valorCalculoVolumen;
         break;
     }
   double lote=NormalizeDouble(baseLot,2);
   if(lote<minLot) lote=minLot;
   lote=MathFloor(lote/lotStep)*lotStep;
   lote=RoundVolume(lote);
   return(lote);
  }

//--- Gestión de ciclo
bool HayOrdenesAbiertas(bool mismoSimbolo)
  {
   for(int i=OrdersTotal()-1;i>=0;i--)
     {
      if(!OrderSelect(i,SELECT_BY_POS,MODE_TRADES)) continue;
      if(mismoSimbolo && OrderSymbol()!=Symbol()) continue;
      return(true);
     }
   return(false);
  }

bool CondicionNoInicio()
  {
   if(noIniCiclo_si_OrdenAbierta==0) return(false);
   if(noIniCiclo_si_OrdenAbierta==1) return(HayOrdenesAbiertas(true));
   if(noIniCiclo_si_OrdenAbierta==2) return(HayOrdenesAbiertas(false));
   return(false);
  }

bool CheckProgramacion(int hora,int minuto,int ordenTipo)
  {
   datetime now=TimeCurrent();
   if(TimeHour(now)==hora && TimeMinute(now)==minuto)
     {
      ordenInicialTipo = (ordenTipo==TIPO_SELL ? OP_SELL : OP_BUY);
      return(true);
     }
   return(false);
  }

bool LineaAlcanzada()
  {
   int total=ObjectsTotal();
   for(int i=0;i<total;i++)
     {
      string name=ObjectName(i);
      int type=ObjectType(name);
      if(type!=OBJ_HLINE && type!=OBJ_TREND) continue;
      if(ObjectGetInteger(0,name,OBJPROP_SELECTED)) continue;
      double precio=0;
      if(type==OBJ_HLINE)
         precio=ObjectGetDouble(0,name,OBJPROP_PRICE);
      else
         precio=ObjectGetDouble(0,name,OBJPROP_PRICE1);
      double bid=Bid,ask=Ask;
      if((type==OBJ_HLINE && (bid>=precio || ask<=precio)) || (type==OBJ_TREND && (MathAbs(bid-precio)<=Point*3)))
        {
         if(borrar_LH_LT_Alcanzada)
            ObjectDelete(name);
         return(true);
        }
     }
   return(false);
  }

bool DebeIniciarCiclo()
  {
   if(cicloIniciado) return(false);
   if(CondicionNoInicio()) return(false);
   if(!DiaPermitido() || !HoraPermitida()) return(false);

   datetime now=TimeCurrent();
   if(inicio1Ciclo_activo && CheckProgramacion(inicio1Ciclo_horaVela,inicio1Ciclo_minutoVela,inicio1Ciclo_OrdenTipo))
      return(true);
   if(inicio2Ciclo_activo && CheckProgramacion(inicio2Ciclo_horaVela,inicio2Ciclo_minutoVela,inicio2Ciclo_OrdenTipo))
      return(true);

   if(LineaAlcanzada()) return(true);
   return(false);
  }

bool AbrirOrdenInicial()
  {
   double lote=CalcularPrimerLote();
   double precio=0;
   double sl=0,tp=0;
   int slip=ticsDeslizamiento;

   if(TSC_activo!=TSC_OFF)
     {
      // cuando TSC activo no usamos TP ni SL en la apertura
      tp=0; sl=0;
     }
   else
     {
      if(ordenInicialTipo==OP_BUY)
        {
         tp=NormalizeDouble(Ask + ticsTakeProfit*Point,Digits);
         if(stopLoss_Seguridad>0)
            sl=NormalizeDouble(Ask - stopLoss_Seguridad*Point,Digits);
        }
      else
        {
         tp=NormalizeDouble(Bid - ticsTakeProfit*Point,Digits);
         if(stopLoss_Seguridad>0)
            sl=NormalizeDouble(Bid + stopLoss_Seguridad*Point,Digits);
        }
     }

   int ticket=OrderSend(Symbol(),ordenInicialTipo,lote,ordenInicialTipo==OP_BUY?Ask:Bid,slip,sl,tp,"Ciclo",magicNumber,0,clrDodgerBlue);
   if(ticket<0)
     {
      WriteLog(StringFormat("Fallo al abrir orden inicial. Error %d",GetLastError()));
      return(false);
     }
   WriteLog(StringFormat("Orden inicial %d abierta tipo %d lote %.2f",ticket,ordenInicialTipo,lote));
   ordenesEnCiclo=1;
   cicloIniciado=true;
   if(alertaInicioCiclo) LanzarAlerta("Ciclo iniciado en "+Symbol());
   return(true);
  }

void AplicarBreakEvenTrailing(int ticket,bool esGPO,int tsOverride)
  {
   if(!OrderSelect(ticket,SELECT_BY_TICKET)) return;
   double beneficio=OrderProfit()+OrderSwap()+OrderCommission();
   double distancia=OrderType()==OP_BUY ? (Bid-OrderOpenPrice()) : (OrderOpenPrice()-Ask);
   double ticks=distancia/Point;

   int beTics = esGPO ? GPO_ticsBreakEven : ticsAdicionalesBreakEven;
   int tsTics = esGPO ? GPO_ticsTrailingStop : tsOverride;

   if(beTics>0 && ticks>=beTics)
     {
      double nuevoSL=OrderType()==OP_BUY ? OrderOpenPrice()+ticsAdicionalesBreakEven*Point : OrderOpenPrice()-ticsAdicionalesBreakEven*Point;
      nuevoSL=NormalizeDouble(nuevoSL,Digits);
      OrderModify(ticket,OrderOpenPrice(),nuevoSL,OrderTakeProfit(),OrderExpiration(),clrGreen);
     }

   if(tsTics>0 && ticks>=tsTics)
     {
      double nuevoSL=OrderType()==OP_BUY ? Bid - tsTics*Point : Ask + tsTics*Point;
      nuevoSL=NormalizeDouble(nuevoSL,Digits);
      OrderModify(ticket,OrderOpenPrice(),nuevoSL,OrderTakeProfit(),OrderExpiration(),clrRed);
     }
  }

void GestionarGPO()
  {
   if(!GPO_activa || ordenesEnCiclo==0) return;

   for(int i=OrdersTotal()-1;i>=0;i--)
     {
      if(!OrderSelect(i,SELECT_BY_POS,MODE_TRADES)) continue;
      if(OrderMagicNumber()!=magicNumber || OrderSymbol()!=Symbol()) continue;
      AplicarBreakEvenTrailing(OrderTicket(),true,0);
     }
  }

bool BeneficioCicloAlcanzado()
  {
   double profit=0;
   int cuentaOrdenes=0;
   for(int i=OrdersTotal()-1;i>=0;i--)
     {
      if(!OrderSelect(i,SELECT_BY_POS,MODE_TRADES)) continue;
      if(OrderMagicNumber()!=magicNumber || OrderSymbol()!=Symbol()) continue;
      profit+=OrderProfit()+OrderSwap()+OrderCommission();
      cuentaOrdenes++;
     }
   if(numOrdenCierreCicloProfit>0 && cuentaOrdenes>=numOrdenCierreCicloProfit && profit>=valorProfitCierreCiclo)
      return(true);
   if(TSC_activo!=TSC_OFF && profit>=valorCalculoVolumen)
      return(true);
   return(false);
  }

void CerrarCicloCompleto(string motivo)
  {
   for(int i=OrdersTotal()-1;i>=0;i--)
     {
      if(!OrderSelect(i,SELECT_BY_POS,MODE_TRADES)) continue;
      if(OrderMagicNumber()!=magicNumber || OrderSymbol()!=Symbol()) continue;
      OrderClose(OrderTicket(),OrderLots(),OrderType()==OP_BUY?Bid:Ask,ticsDeslizamiento,clrGray);
     }
   WriteLog("Ciclo cerrado: "+motivo);
   if(alertaFinCiclo) LanzarAlerta("Ciclo cerrado: "+motivo);
   cicloIniciado=false;
   ordenesEnCiclo=0;
  }

void GestionarTSC()
  {
   if(TSC_activo==TSC_OFF || !cicloIniciado) return;
   if(!BeneficioCicloAlcanzado()) return;

   // estrategia simplificada: cierre parcial o trailing según TSC
   for(int i=OrdersTotal()-1;i>=0;i--)
     {
      if(!OrderSelect(i,SELECT_BY_POS,MODE_TRADES)) continue;
      if(OrderMagicNumber()!=magicNumber || OrderSymbol()!=Symbol()) continue;

      if(TSC_activo==TSC_NORMAL)
        {
         // Cerrar órdenes perdedoras, mantener la última ganadora con BE + trailing
         if(OrderProfit()<0)
           {
            OrderClose(OrderTicket(),OrderLots(),OrderType()==OP_BUY?Bid:Ask,ticsDeslizamiento,clrDarkGray);
            continue;
           }
         double partialLot=MathMax(CalcularPrimerLote(),MarketInfo(Symbol(),MODE_MINLOT));
         double closeLot=MathMax(OrderLots()-partialLot,0);
         if(closeLot>0)
            OrderClose(OrderTicket(),closeLot,OrderType()==OP_BUY?Bid:Ask,ticsDeslizamiento,clrYellow);
         AplicarBreakEvenTrailing(OrderTicket(),false,TSC_ticsTrailingStop);
        }
      else if(TSC_activo==TSC_SUPER)
        {
         int tscTrailingStop=TSC_ticsTrailingStop<50 ? 50 : TSC_ticsTrailingStop;
         if(OrderProfit()<0)
           {
            OrderClose(OrderTicket(),OrderLots(),OrderType()==OP_BUY?Bid:Ask,ticsDeslizamiento,clrDarkGray);
            continue;
           }
         // mover SL a empate
         double be=OrderType()==OP_BUY ? OrderOpenPrice()+ticsAdicionalesBreakEven*Point : OrderOpenPrice()-ticsAdicionalesBreakEven*Point;
         OrderModify(OrderTicket(),OrderOpenPrice(),NormalizeDouble(be,Digits),OrderTakeProfit(),OrderExpiration(),clrGreen);
         AplicarBreakEvenTrailing(OrderTicket(),false,tscTrailingStop);
        }
     }

   CerrarCicloCompleto("TSC ejecutado");
   if(TSC_reinicioCiclo)
     {
      ordenInicialTipo=TSC_ordenTipoReinicioCiclo==TIPO_SELL?OP_SELL:OP_BUY;
      AbrirOrdenInicial();
     }
  }

void RevisarOrdenesExternas()
  {
   for(int i=OrdersHistoryTotal()-1;i>=0;i--)
     {
      if(!OrderSelect(i,SELECT_BY_POS,MODE_HISTORY)) continue;
      if(OrderMagicNumber()!=magicNumber || OrderSymbol()!=Symbol()) continue;
      // si existe una orden cerrada recientemente y el ciclo sigue marcado, cerramos
      if(OrderCloseTime()>TimeCurrent()-PeriodSeconds())
         CerrarCicloCompleto("Orden cerrada externamente");
     }
  }

void GestionarCiclo()
  {
   GestionarGPO();
   GestionarTSC();

   if(BeneficioCicloAlcanzado())
     {
      CerrarCicloCompleto("Profit objetivo alcanzado");
      if(reinicioAutomaticoCiclo)
         AbrirOrdenInicial();
      else if(GPO_activa && GPO_reinicioCiclo)
        {
         ordenInicialTipo=GPO_ordenTipoReinicioCiclo==TIPO_SELL?OP_SELL:OP_BUY;
         AbrirOrdenInicial();
        }
     }

   // control de límite de órdenes
   if(numMaxOrdenesCiclo>0 && ordenesEnCiclo>=numMaxOrdenesCiclo)
      return;

   // lógica básica para añadir cobertura cuando precio alcanza distancia definida
   if(cicloIniciado && TSC_activo==TSC_OFF)
     {
      double ultimaApertura=0;
      int ultimaTipo=-1;
      double ultimaPrecio=0;
      double ultimoLote=CalcularPrimerLote();
      for(int i=OrdersTotal()-1;i>=0;i--)
        {
         if(!OrderSelect(i,SELECT_BY_POS,MODE_TRADES)) continue;
         if(OrderMagicNumber()!=magicNumber || OrderSymbol()!=Symbol()) continue;
         if(OrderOpenTime()>ultimaApertura)
           {
            ultimaApertura=OrderOpenTime();
            ultimaTipo=OrderType();
            ultimaPrecio=OrderOpenPrice();
            ultimoLote=OrderLots();
           }
        }
      if(ultimaTipo!=-1)
        {
         double distancia=ticsDistanciaOrdenes*Point;
         bool abrir=false;
         int nuevoTipo=(ultimaTipo==OP_BUY)?OP_SELL:OP_BUY;
         if(nuevoTipo==OP_BUY && (Ask<=ultimaPrecio-distancia)) abrir=true;
         if(nuevoTipo==OP_SELL && (Bid>=ultimaPrecio+distancia)) abrir=true;
         if(abrir)
           {
            double lote=ultimoLote*(1.0 + (double)ticsDistanciaOrdenes/(double)ticsTakeProfit);
            lote=RoundVolume(lote);
            int ticket=OrderSend(Symbol(),nuevoTipo,lote,nuevoTipo==OP_BUY?Ask:Bid,ticsDeslizamiento,0,0,"Cobertura",magicNumber,0,clrOrange);
            if(ticket>0)
              {
               ordenesEnCiclo++;
               WriteLog(StringFormat("Orden cobertura %d tipo %d lote %.2f",ticket,nuevoTipo,lote));
              }
           }
        }
     }
  }

// ------------------------------------------------------------------
//| Funciones estándar                                               |
// ------------------------------------------------------------------
int OnInit()
  {
   WriteLog("Inicializando robot");
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   CerrarLog();
  }

void OnTick()
  {
   RefreshRates();
   RevisarOrdenesExternas();
   if(!cicloIniciado)
     {
      if(DebeIniciarCiclo())
         AbrirOrdenInicial();
     }
   else
     {
      GestionarCiclo();
     }
  }

// ------------------------------------------------------------------
