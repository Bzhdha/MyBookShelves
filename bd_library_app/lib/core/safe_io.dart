import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

const kMaxZip=1024*1024*1024,kMaxTotal=2*1024*1024*1024,kMaxJson=100*1024*1024,kMaxImg=30*1024*1024;
final _idRe=RegExp(r'^[A-Za-z0-9_-]{1,128}$');

/// Identifiant utilisable comme nom de fichier (ni séparateur, ni « .. »).
bool isSafeId(String s)=>_idRe.hasMatch(s);

/// Passe http en https ; null si l'URL n'est pas une adresse web.
Uri? httpsUri(String? s){final u=Uri.tryParse(s?.trim()??'');if(u==null||u.host.isEmpty)return null;if(u.scheme=='https')return u;return u.scheme=='http'?Uri(scheme:'https',host:u.host,path:u.path,query:u.hasQuery?u.query:null):null;}

/// Lit un fichier JSON d'import en bornant sa taille.
Future<String> readJsonFile(File f,{int max=kMaxJson})async{if(await f.length()>max)throw const FormatException('Fichier trop volumineux');return f.readAsString();}

/// Ouvre un ZIP d'import en bornant sa taille et sa taille décompressée annoncée ([readEntry] borne la taille réelle).
/// Liens symboliques refusés : ZipDecoder les décompresse sans limite dès l'ouverture.
Future<Archive> openZip(File f,{int maxZip=kMaxZip,int maxTotal=kMaxTotal})async{
if(await f.length()>maxZip)throw const FormatException('Archive trop volumineuse');
final b=await f.readAsBytes();
for(final h in (ZipDirectory()..read(InputMemoryStream(b))).fileHeaders){if((h.externalFileAttributes>>16)&0xf000==0xa000)throw const FormatException('Lien symbolique refusé');}
final a=ZipDecoder().decodeBytes(b);var t=0;
for(final e in a.files){t+=e.size;if(e.size<0||t>maxTotal)throw const FormatException('Archive décompressée trop volumineuse');}
return a;}

/// Décompresse une entrée en s'arrêtant dès que [max] octets réels sont dépassés, quelle que soit la taille annoncée.
Uint8List readEntry(ArchiveFile e,int max){
final r=e.rawContent;if(r==null)return Uint8List(0);
final m=r is ZipFile?r.compressionMethod:CompressionType.none;
if(m!=CompressionType.none&&m!=CompressionType.deflate)throw const FormatException('Compression non prise en charge');
final d=r.getStream(decompress:false).toUint8List(),o=_Cap(max);
if(m==CompressionType.none){o.add(d);}else{final s=ZLibCodec(raw:true).decoder.startChunkedConversion(o);for(var i=0;i<d.length;i+=65536){s.add(Uint8List.sublistView(d,i,i+65536<d.length?i+65536:d.length));}s.close();}
return o.b.takeBytes();}
class _Cap implements Sink<List<int>>{_Cap(this.max);final int max;final b=BytesBuilder(copy:false);
@override void add(List<int> d){if(b.length+d.length>max)throw const FormatException('Entrée ZIP trop volumineuse');b.add(d);}
@override void close(){}}

/// Extrait les images de covers/ vers [dir] ; ignore celles au nom invalide, illisibles ou trop grandes.
Future<void> extractCovers(Archive a,Directory dir,{int max=kMaxImg,int maxTotal=kMaxTotal})async{var t=0;
for(final f in a.files){
if(!f.isFile||!f.name.startsWith('covers/')||f.size>max)continue;
final n=p.basename(f.name);
if(!isSafeId(p.basenameWithoutExtension(n))||!const{'.jpg','.jpeg','.png','.webp'}.contains(p.extension(n).toLowerCase()))continue;
final Uint8List b;try{b=readEntry(f,max);}on FormatException{continue;}
if((t+=b.length)>maxTotal)throw const FormatException('Archive décompressée trop volumineuse');
await File(p.join(dir.path,n)).writeAsBytes(b,flush:true);}}

/// Lit une entrée JSON d'un ZIP ; erreur si absente ou trop grande.
Map<String,dynamic> zipJson(Archive a,String n,{int max=kMaxJson}){
final e=a.files.firstWhere((f)=>f.name==n,orElse:()=>throw StateError('$n introuvable dans le ZIP'));
return jsonDecode(utf8.decode(readEntry(e,max))) as Map<String,dynamic>;}

/// GET en HTTPS uniquement (redirections comprises), borné en taille et en durée.
Future<({Uint8List bytes,String type})?> fetchHttps(String? url,{http.Client? client,int max=kMaxImg,Duration timeout=const Duration(seconds:20)})async{
final c=client??http.Client();
Future<({Uint8List bytes,String type})?> run()async{
var u=httpsUri(url);
for(var i=0;i<6&&u!=null;i++){
final r=await c.send(http.Request('GET',u)..followRedirects=false);
final l=r.headers['location'];
if(r.statusCode>=300&&r.statusCode<400&&l!=null){await r.stream.listen((_){}).cancel();u=httpsUri(u.resolve(l).toString());continue;}
if(r.statusCode!=200||(r.contentLength??0)>max){await r.stream.listen((_){}).cancel();return null;}
final b=BytesBuilder(copy:false);
await for(final d in r.stream){b.add(d);if(b.length>max)return null;}
return(bytes:b.takeBytes(),type:(r.headers['content-type']??'').toLowerCase());}
return null;}
try{return await run().timeout(timeout);}finally{if(client==null)c.close();}}
