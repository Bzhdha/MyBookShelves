import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../settings/data/app_lock_store.dart';
import 'app_lock_screen.dart';

/// Verrou placé au-dessus du Navigator : masque toutes les pages et dialogues, pas seulement l'accueil.
class AppLockGate extends StatefulWidget{const AppLockGate({super.key,required this.child});final Widget child;@override State<AppLockGate> createState()=>_AppLockGateState();}
class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver{
late bool _l;
@override void initState(){super.initState();_l=context.read<AppLockStore>().enabled;WidgetsBinding.instance.addObserver(this);}
@override void dispose(){WidgetsBinding.instance.removeObserver(this);super.dispose();}
@override void didChangeAppLifecycleState(AppLifecycleState s){if(s==AppLifecycleState.paused&&!_l&&context.read<AppLockStore>().enabled)setState(()=>_l=true);}
@override Widget build(BuildContext c)=>Stack(fit:StackFit.expand,children:[
ExcludeFocus(excluding:_l,child:Offstage(offstage:_l,child:TickerMode(enabled:!_l,child:widget.child))),
if(_l)AppLockScreen(onUnlocked:(){if(mounted)setState(()=>_l=false);}),
]);}
