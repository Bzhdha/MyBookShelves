import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:http/http.dart' as http;

const kMaxZip=1024*1024*1024,kMaxTotal=2*1024*1024*1024,kMaxJson=100*1024*1024,kMaxImg=30*1024*1024;
final _idRe=RegExp(r'^[A-Za-z0-9_-]{1,128}$');

/// Identifiant utilisable comme nom de fichier (ni séparateur, ni « .. »).
bool isSafeId(String s)=>_idRe.hasMatch(s);

/// Passe http en https ; null si l'URL n'est pas une adresse web.
Uri? httpsUri(String? s){final u=Uri.tryParse(s?.trim()??'');if(u==null||u.host.isEmpty)return null;if(u.scheme=='https')return u;return u.scheme=='http'?Uri(scheme:'https',host:u.host,path:u.path,query:u.hasQuery?u.query:null):null;}

/// Lit un fichier JSON d'import en bornant sa taille.
Future<String> readJsonFile(File f,{int max=kMaxJson})async{if(await f.length()>max)throw const FormatException('Fichier trop volumineux');return f.readAsString();}

/// Ouvre un ZIP d'import en bornant sa taille et sa taille décompressée annoncée.
Future<Archive> openZip(File f,{int maxZip=kMaxZip,int maxTotal=kMaxTotal})async{
if(await f.length()>maxZip)throw const FormatException('Archive trop volumineuse');
final a=ZipDecoder().decodeBytes(await f.readAsBytes());var t=0;
for(final e in a.files){t+=e.size;if(e.size<0||t>maxTotal)throw const FormatException('Archive décompressée trop volumineuse');}
return a;}

/// Lit une entrée JSON d'un ZIP ; erreur si absente ou trop grande.
Map<String,dynamic> zipJson(Archive a,String n,{int max=kMaxJson}){
final e=a.files.firstWhere((f)=>f.name==n,orElse:()=>throw StateError('$n introuvable dans le ZIP'));
if(e.size>max)throw FormatException('$n trop volumineux');
return jsonDecode(utf8.decode(e.content as List<int>)) as Map<String,dynamic>;}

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
