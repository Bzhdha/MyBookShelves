import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../settings/data/app_lock_store.dart';
import 'app_lock_screen.dart';

/// Verrou : masque toutes les pages et dialogues via le `builder` de MaterialApp, à fournir par [app].
/// Placé au-dessus de MaterialApp pour recevoir le bouton Retour avant le Navigator et l'ignorer si verrouillé.
class AppLockGate extends StatefulWidget{const AppLockGate({super.key,required this.app});final Widget Function(TransitionBuilder) app;@override State<AppLockGate> createState()=>_AppLockGateState();}
class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver{
late bool _l;
@override void initState(){super.initState();_l=context.read<AppLockStore>().enabled;WidgetsBinding.instance.addObserver(this);}
@override void dispose(){WidgetsBinding.instance.removeObserver(this);super.dispose();}
@override void didChangeAppLifecycleState(AppLifecycleState s){if(s==AppLifecycleState.paused&&!_l&&context.read<AppLockStore>().enabled)setState(()=>_l=true);}
@override Future<bool> didPopRoute()async=>_l;
@override bool handleStartBackGesture(PredictiveBackEvent e)=>_l;
@override Widget build(BuildContext c)=>widget.app(_wrap);
Widget _wrap(BuildContext c,Widget? w)=>Stack(fit:StackFit.expand,children:[
ExcludeFocus(excluding:_l,child:Offstage(offstage:_l,child:TickerMode(enabled:!_l,child:w!))),
if(_l)AppLockScreen(onUnlocked:(){if(mounted)setState(()=>_l=false);}),
]);}
