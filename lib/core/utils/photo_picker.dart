import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../errors/app_exception.dart';

enum PhotoPickAction { gallery, camera, remove }

/// Sélecteur et compresseur d'image natif Android (aucune dépendance externe,
/// stockage direct en base64 JPEG compressé compatible Firebase Spark gratuit).
class PhotoPicker {
  PhotoPicker._();

  static const MethodChannel _channel = MethodChannel(
    'tn.tawsila.tawsila/image_picker',
  );

  static Future<String?> pickFromGallery({
    int maxSize = 300,
    int maxBytes = 55000,
  }) => _invoke('pickGallery', maxSize: maxSize, maxBytes: maxBytes);

  static Future<String?> pickFromCamera({
    int maxSize = 300,
    int maxBytes = 55000,
  }) => _invoke('pickCamera', maxSize: maxSize, maxBytes: maxBytes);

  static Future<String?> _invoke(
    String method, {
    required int maxSize,
    required int maxBytes,
  }) async {
    try {
      return await _channel.invokeMethod<String>(method, {
        'maxSize': maxSize,
        'maxBytes': maxBytes,
      });
    } on MissingPluginException {
      throw const AppException(
        'La sélection de photo est disponible uniquement sur l’application '
        'Android.',
      );
    } on PlatformException catch (e) {
      throw AppException(e.message ?? 'Impossible d’accéder à l’image.');
    }
  }

  /// Décode une URI `data:image/...;base64,...` en octets affichables par
  /// `Image.memory`. Retourne `null` si la chaîne est vide ou invalide.
  static Uint8List? decodeDataUri(String? value) {
    if (value == null || value.isEmpty) return null;
    if (!value.startsWith('data:image/')) return null;
    final comma = value.indexOf(',');
    if (comma < 0 || comma + 1 >= value.length) return null;
    try {
      return base64Decode(value.substring(comma + 1));
    } catch (_) {
      return null;
    }
  }

  /// Feuille modale proposant Galerie / Caméra / Supprimer.
  /// Retourne `''` pour supprimer, une chaîne non vide pour la nouvelle photo,
  /// ou `null` si annulé.
  static Future<String?> pickWithSheet(
    BuildContext context, {
    required bool hasPhoto,
    int maxSize = 300,
    int maxBytes = 55000,
  }) async {
    final action = await showModalBottomSheet<PhotoPickAction>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choisir depuis la galerie'),
              onTap: () => Navigator.of(ctx).pop(PhotoPickAction.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Prendre une photo'),
              onTap: () => Navigator.of(ctx).pop(PhotoPickAction.camera),
            ),
            if (hasPhoto)
              ListTile(
                leading: const Icon(
                  Icons.delete_outline_rounded,
                  color: Colors.red,
                ),
                title: const Text(
                  'Supprimer la photo',
                  style: TextStyle(color: Colors.red),
                ),
                onTap: () => Navigator.of(ctx).pop(PhotoPickAction.remove),
              ),
          ],
        ),
      ),
    );
    if (action == null) return null;
    if (action == PhotoPickAction.remove) return '';
    if (action == PhotoPickAction.gallery) {
      return pickFromGallery(maxSize: maxSize, maxBytes: maxBytes);
    }
    return pickFromCamera(maxSize: maxSize, maxBytes: maxBytes);
  }
}
