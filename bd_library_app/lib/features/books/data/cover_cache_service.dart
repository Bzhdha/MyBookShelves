import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

import '../../../core/safe_io.dart';

/// Télécharge une couverture (depuis coverUrl) et la stocke dans /documents/covers/.
/// Gère aussi la sauvegarde des photos prises au scan (couverture et dos).
class CoverCacheService {
  Future<Directory> coversDir() async {
    final doc = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(doc.path, 'covers'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Sauvegarde une image locale (bytes JPEG) pour un livre.
  /// [suffix] : 'cover' => couverture (fichier bookId.jpg), 'back' => dos (bookId_back.jpg).
  /// Retourne le chemin du fichier.
  Future<String> saveLocalImage({
    required String bookId,
    required List<int> imageBytes,
    String suffix = 'cover',
  }) async {
    final dir = await coversDir();
    final name = suffix == 'cover' ? bookId : '${bookId}_back';
    final path = p.join(dir.path, '$name.jpg');
    await File(path).writeAsBytes(imageBytes, flush: true);
    return path;
  }

  /// Retourne le chemin attendu pour la photo du dos (sans vérifier l'existence).
  Future<String> backCoverPathForBook(String bookId) async {
    final dir = await coversDir();
    return p.join(dir.path, '${bookId}_back.jpg');
  }

  /// Échange le contenu des fichiers couverture et dos (inverser les images).
  /// [coverPath] : chemin actuel de la couverture (ex. .../covers/<bookId>.jpg).
  /// [backPath] : chemin du dos (ex. .../covers/<bookId>_back.jpg).
  Future<void> swapCoverAndBack(String coverPath, String backPath) async {
    final coverFile = File(coverPath);
    final backFile = File(backPath);
    if (!await coverFile.exists() || !await backFile.exists()) return;
    final coverBytes = await coverFile.readAsBytes();
    final backBytes = await backFile.readAsBytes();
    await backFile.writeAsBytes(coverBytes, flush: true);
    await coverFile.writeAsBytes(backBytes, flush: true);
  }

  /// Télécharge le dos (HTTPS, taille bornée) ; chemin local, ou null si échec.
  Future<String?> downloadBackCover({required String bookId,required String? url,http.Client? client})async{if(!isSafeId(bookId))return null;try{final r=await fetchHttps(url,client:client);return r==null||r.bytes.isEmpty?null:await saveLocalImage(bookId:bookId,imageBytes:r.bytes,suffix:'back');}catch(_){return null;}}

  /// Retourne le path local (ou null si échec).
  /// Le fichier est nommé "<bookId>.<ext>"
  Future<String?> downloadCoverToLocalPath({
    required String bookId,
    required String? coverUrl,
  }) async {
    if (!isSafeId(bookId)) return null;

    try {
      final res = await fetchHttps(coverUrl);
      if (res == null || res.bytes.isEmpty) return null;

      String ext = '.jpg';
      final ct = res.type;
      if (ct.contains('png')) ext = '.png';
      if (ct.contains('webp')) ext = '.webp';

      final dir = await coversDir();
      final file = File(p.join(dir.path, '$bookId$ext'));
      await file.writeAsBytes(res.bytes, flush: true);
      return file.path;
    } catch (_) {
      return null;
    }
  }
}
