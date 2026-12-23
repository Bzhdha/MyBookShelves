import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:bd_library_app/core/safe_io.dart';
import 'package:bd_library_app/features/books/data/cover_cache_service.dart';
import 'package:bd_library_app/models/export_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
class _Cache extends CoverCacheService{_Cache(this.d);final Directory d;@override Future<Directory> coversDir()async=>d;}
/// ZIP dont chaque entrée annonce 10 octets ; [link] en fait des liens symboliques.
Uint8List _lie(Map<String,int> m,{bool link=false}){final a=Archive();m.forEach((n,l)=>a.addFile(ArchiveFile(n,l,Uint8List(l))));
final b=Uint8List.fromList(ZipEncoder().encode(a)),v=ByteData.sublistView(b);
for(var i=0;i<b.length-46;i++){final s=v.getUint32(i,Endian.little);if(s==0x04034b50)v.setUint32(i+22,10,Endian.little);if(s==0x02014b50){v.setUint32(i+24,10,Endian.little);if(link){v.setUint8(i+5,3);v.setUint32(i+38,0xa1ff0000,Endian.little);}}}return b;}
void main(){
test('isSafeId refuse les chemins',(){expect(isSafeId('3f2b8c1e-0a4d-4c55-9f0e-1b2c3d4e5f60'),isTrue);for(final s in['','../x','a/b',r'a\b','/etc/x','..','a.b'])expect(isSafeId(s),isFalse,reason:s);});
test('un livre importé avec un id piégé est rejeté',()=>expect(()=>ExportBook.fromJson({'id':'../../x','title':'t','updatedAt':'2024-01-01T00:00:00Z'}),throwsFormatException));
test('httpsUri',(){expect('${httpsUri('http://a.fr/x?y=1')}','https://a.fr/x?y=1');expect('${httpsUri('https://a.fr/x')}','https://a.fr/x');expect(httpsUri('file:///etc/x'),isNull);expect(httpsUri(null),isNull);});
test('fetchHttps reste en HTTPS après redirection',()async{final v=<String>[];final c=MockClient((r)async{v.add('${r.url}');return v.length==1?http.Response('',302,headers:{'location':'http://b.fr/i.png'}):http.Response('ok',200,headers:{'content-type':'image/png'});});final r=await fetchHttps('http://a.fr/i',client:c);expect(v,['https://a.fr/i','https://b.fr/i.png']);expect(r!.bytes.length,2);expect(r.type,'image/png');});
test('fetchHttps refuse une réponse trop grande',()async=>expect(await fetchHttps('https://a.fr',client:MockClient((_)async=>http.Response('x'*50,200)),max:10),isNull));
group('zip',(){late Directory d;setUp(()=>d=Directory.systemTemp.createTempSync());tearDown(()=>d.deleteSync(recursive:true));
File z(){final a=Archive()..addFile(ArchiveFile('library.json',9,'{"a": 12}'.codeUnits));return File('${d.path}/a.zip')..writeAsBytesSync(ZipEncoder().encode(a));}
test('lit une archive valide',()async=>expect(zipJson(await openZip(z()),'library.json'),{'a':12}));
test('taille annoncée mensongère : décompression interrompue',()async{final f=File('${d.path}/b.zip')..writeAsBytesSync(_lie({'library.json':5000000}));final a=await openZip(f);expect(a.files.first.size,10);expect(()=>zipJson(a,'library.json',max:1000000),throwsFormatException);});
test('lien symbolique refusé',()async{final f=File('${d.path}/l.zip')..writeAsBytesSync(_lie({'x':5000000},link:true));await expectLater(openZip(f),throwsFormatException);});
test('couvertures : garde les valides, ignore les trop grandes et les noms piégés',()async{final f=File('${d.path}/c.zip')..writeAsBytesSync(_lie({'covers/ok.jpg':500,'covers/gros.jpg':5000000,'covers/a.b.jpg':5,'covers/x.sh':5}));final o=Directory('${d.path}/o')..createSync();
await extractCovers(await openZip(f),o,max:1000);expect([for(final e in o.listSync())e.uri.pathSegments.last],['ok.jpg']);expect(File('${o.path}/ok.jpg').lengthSync(),500);
await expectLater(extractCovers(await openZip(f),o,max:1000,maxTotal:100),throwsFormatException);});
test('dos de couverture : HTTPS imposé, taille bornée',()async{final v=<String>[];final s=_Cache(d);
final r=await s.downloadBackCover(bookId:'l1',url:'http://a.fr/d.jpg',client:MockClient((q)async{v.add('${q.url}');return http.Response('img',200);}));expect(v,['https://a.fr/d.jpg']);expect(File(r!).readAsStringSync(),'img');expect(r,endsWith('l1_back.jpg'));
expect(await s.downloadBackCover(bookId:'l2',url:'https://a.fr',client:MockClient((_)async=>http.Response.bytes(Uint8List(kMaxImg+1),200))),isNull);});
test('refuse les archives trop grandes',()async{final f=z();await expectLater(openZip(f,maxZip:5),throwsFormatException);await expectLater(openZip(f,maxTotal:5),throwsFormatException);expect(()=>zipJson(Archive(),'x'),throwsStateError);});
});}
