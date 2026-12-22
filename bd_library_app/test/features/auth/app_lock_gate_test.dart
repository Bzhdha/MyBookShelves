import 'package:bd_library_app/features/auth/ui/app_lock_gate.dart';
import 'package:bd_library_app/features/settings/data/app_lock_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
Future<void> _app(WidgetTester t,bool on)async{SharedPreferences.setMockInitialValues({'app_lock_enabled':on});final s=AppLockStore();await s.load();await t.pumpWidget(ChangeNotifierProvider<AppLockStore>.value(value:s,child:MaterialApp(builder:(_,c)=>AppLockGate(child:c!),home:Builder(builder:(c)=>TextButton(onPressed:()=>Navigator.push(c,MaterialPageRoute(builder:(_)=>const Scaffold(body:Text('secret')))),child:const Text('ouvrir'))))));await t.pump();}
void _bg(WidgetTester t){for(final s in[AppLifecycleState.inactive,AppLifecycleState.hidden,AppLifecycleState.paused,AppLifecycleState.hidden,AppLifecycleState.inactive,AppLifecycleState.resumed])t.binding.handleAppLifecycleStateChanged(s);}
void main(){
testWidgets('verrouillé dès le démarrage',(t)async{await _app(t,true);expect(find.text('ouvrir'),findsNothing);expect(find.text('Déverrouillez pour continuer'),findsOneWidget);});
testWidgets('une page poussée est masquée au retour',(t)async{await _app(t,false);await t.tap(find.text('ouvrir'));await t.pumpAndSettle();expect(find.text('secret'),findsOneWidget);
await t.element(find.text('secret')).read<AppLockStore>().setEnabled(true);_bg(t);await t.pump();expect(find.text('secret'),findsNothing);expect(find.text('Déverrouillez pour continuer'),findsOneWidget);});
testWidgets('verrou désactivé : rien ne change',(t)async{await _app(t,false);_bg(t);await t.pump();expect(find.text('ouvrir'),findsOneWidget);});
}
