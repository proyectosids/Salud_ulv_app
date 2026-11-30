// TARJETA DEL PERFIL (archivo nuevo)
//
// Foto de fondo, foto de perfil sobre ella, nombre, correo, sexo y fecha de
// nacimiento, y una franja con matrícula, edad y "miembro desde". Sin fotos se
// ven un fondo con los colores de la paleta y las iniciales.
//
// CAMBIO (encabezado con degradado): sin foto de fondo, los círculos de color
// se reemplazaron por BrandBackground, el mismo degradado con logo de Inicio.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/core/models/member.dart';
import 'package:salud_ulv_app/src/core/models/personal_info.dart';
import 'package:salud_ulv_app/src/core/models/profile_photo.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/activity_formatters.dart'
    show formatShortMonth;
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/fomaters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/brand_header.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/profile_avatar.dart';

class ProfileHeaderCard extends StatelessWidget {
  const ProfileHeaderCard({
    super.key,
    required this.member,
    required this.photos,
    required this.onEditPhoto,
    this.saving,
  });

  static const double _coverHeight = 132;
  static const double _avatarSize = 96;

  final Member member;
  final ProfilePhotos photos;
  final void Function(ProfilePhotoKind kind) onEditPhoto;

  /// Foto que se está guardando, si hay alguna.
  final ProfilePhotoKind? saving;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final birth = member.dateOfBirth;
    final since = member.createdAt;
    final chips = [
      if (member.gender != null)
        member.gender == 'male' ? 'Masculino' : 'Femenino',
      if (birth != null) formatDateWithWord(birth),
    ];

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(spacing.radiusLg),
        border: Border.all(color: colors.border),
        boxShadow: context.shadows.sm(),
      ),
      child: Column(
        children: [
          // El fondo y, a medio camino, la foto de perfil.
          SizedBox(
            height: _coverHeight + _avatarSize / 2,
            child: Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: _coverHeight,
                  child: _Cover(path: photos.coverPath),
                ),
                if (saving == ProfilePhotoKind.cover)
                  const Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: _coverHeight,
                    child: Center(child: CircularProgressIndicator()),
                  ),
                Positioned(
                  top: spacing.sm,
                  right: spacing.sm,
                  child: IconButton(
                    tooltip: 'Cambiar foto de fondo',
                    onPressed: () => onEditPhoto(ProfilePhotoKind.cover),
                    style: IconButton.styleFrom(
                      backgroundColor: colors.surface.withValues(alpha: 0.9),
                      foregroundColor: colors.textPrimary,
                    ),
                    icon: const Icon(Icons.photo_camera_rounded, size: 20),
                  ),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: _Avatar(
                    member: member,
                    path: photos.avatarPath,
                    size: _avatarSize,
                    saving: saving == ProfilePhotoKind.avatar,
                    onTap: () => onEditPhoto(ProfilePhotoKind.avatar),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              spacing.md,
              spacing.sm,
              spacing.md,
              spacing.md,
            ),
            child: Column(
              children: [
                Text(
                  '${member.firstname} ${member.surname} ${member.lastname}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: context.fontsSize.title,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  member.email ?? '',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: context.fontsSize.caption,
                  ),
                ),
                if (chips.isNotEmpty) ...[
                  SizedBox(height: spacing.sm),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: spacing.sm,
                    runSpacing: spacing.xs,
                    children: [for (final chip in chips) _Chip(chip)],
                  ),
                ],
                SizedBox(height: spacing.md),
                Divider(height: 1, color: colors.border),
                SizedBox(height: spacing.sm),
                IntrinsicHeight(
                  child: Row(
                    children: [
                      _Stat(value: member.userCode ?? '—', label: 'Matrícula'),
                      VerticalDivider(width: 1, color: colors.border),
                      _Stat(
                        value: birth == null
                            ? '—'
                            : '${ageOn(birth, DateTime.now())} años',
                        label: 'Edad',
                      ),
                      VerticalDivider(width: 1, color: colors.border),
                      _Stat(
                        value: since == null
                            ? '—'
                            : '${formatShortMonth(since.month)} ${since.year}',
                        label: 'Miembro desde',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({required this.path});

  final String? path;

  @override
  Widget build(BuildContext context) {
    const fallback = BrandBackground();

    final file = path;
    if (file == null) return fallback;

    return Image.file(
      File(file),
      fit: BoxFit.cover,
      semanticLabel: 'Foto de fondo',
      errorBuilder: (_, _, _) => fallback,
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({
    required this.member,
    required this.path,
    required this.size,
    required this.saving,
    required this.onTap,
  });

  final Member member;
  final String? path;
  final double size;
  final bool saving;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final inner = size - 8;
    final initials = InitialsAvatar(
      firstName: member.firstname ?? '',
      lastName: member.surname ?? '',
      size: inner,
    );

    return Semantics(
      button: true,
      label: 'Cambiar foto de perfil',
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.surface,
                ),
                child: ProfileAvatar(
                  path: path,
                  size: inner,
                  fallback: initials,
                ),
              ),
              if (saving) const Center(child: CircularProgressIndicator()),
              Positioned(
                right: 0,
                bottom: 2,
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors.secondary,
                    border: Border.all(color: colors.surface, width: 2),
                  ),
                  child: Icon(
                    Icons.photo_camera_rounded,
                    size: 15,
                    color: colors.readableOn(
                      colors.secondary,
                      preferred: colors.surface,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.sm + spacing.xs,
        vertical: spacing.xs,
      ),
      decoration: BoxDecoration(
        color: colors.softFill,
        borderRadius: BorderRadius.circular(spacing.lg),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: colors.onSoftFill,
          fontSize: context.fontsSize.details,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Expanded(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: context.spacing.xs),
        child: Column(
          children: [
            // Una matrícula larga se reduce en lugar de cortarse.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: TextStyle(
                  color: colors.softTitle,
                  fontSize: context.fontsSize.body,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: context.fontsSize.details,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
