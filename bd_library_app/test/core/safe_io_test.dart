import 'dart:io';
import 'package:archive/archive.dart';
import 'package:bd_library_app/core/safe_io.dart';
import 'package:bd_library_app/models/export_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
void main(){
test('isSafeId refuse les chemins',(){expect(isSafeId('3f2b8c1e-0a4d-4c55-9f0e-1b2c3d4e5f60'),isTrue);for(final s in['','../x','a/b',r'a\b','/etc/x','..','a.b'])expect(isSafeId(s),isFalse,reason:s);});
test('un livre importé avec un id piégé est rejeté',()=>expect(()=>ExportBook.fromJson({'id':'../../x','title':'t','updatedAt':'2024-01-01T00:00:00Z'}),throwsFormatException));
test('httpsUri',(){expect('${httpsUri('http://a.fr/x?y=1')}','https://a.fr/x?y=1');expect('${httpsUri('https://a.fr/x')}','https://a.fr/x');expect(httpsUri('file:///etc/x'),isNull);expect(httpsUri(null),isNull);});
test('fetchHttps reste en HTTPS après redirection',()async{final v=<String>[];final c=MockClient((r)async{v.add('${r.url}');return v.length==1?http.Response('',302,headers:{'location':'http://b.fr/i.png'}):http.Response('ok',200,headers:{'content-type':'image/png'});});final r=await fetchHttps('http://a.fr/i',client:c);expect(v,['https://a.fr/i','https://b.fr/i.png']);expect(r!.bytes.length,2);expect(r.type,'image/png');});
test('fetchHttps refuse une réponse trop grande',()async=>expect(await fetchHttps('https://a.fr',client:MockClient((_)async=>http.Response('x'*50,200)),max:10),isNull));
group('zip',(){late Directory d;setUp(()=>d=Directory.systemTemp.createTempSync());tearDown(()=>d.deleteSync(recursive:true));
File z(){final a=Archive()..addFile(ArchiveFile('library.json',9,'{"a": 12}'.codeUnits));return File('${d.path}/a.zip')..writeAsBytesSync(ZipEncoder().encode(a));}
test('lit une archive valide',()async=>expect(zipJson(await openZip(z()),'library.json'),{'a':12}));
test('refuse les archives trop grandes',()async{final f=z();await expectLater(openZip(f,maxZip:5),throwsFormatException);await expectLater(openZip(f,maxTotal:5),throwsFormatException);expect(()=>zipJson(Archive(),'x'),throwsStateError);});
});}
