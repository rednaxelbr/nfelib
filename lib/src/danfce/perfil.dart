// Copyright (c) 2026, Rednaxel Informática Ltda. Please see the AUTHORS
// file for details. All rights reserved. Use of this source code is governed
// by a BSD-style license that can be found in the LICENSE file.

/// How the QR Code is sent to the printer.
enum ModoQr {
  /// Native command `GS ( k`, supported by most ESC/POS firmwares.
  nativo,

  /// Raster bit image `GS v 0`, for printers without native QR.
  raster,
}

/// Paper cut after the receipt.
enum TipoCorte {
  /// Full cut, `GS V 0`.
  total,

  /// Partial cut, `GS V 1`.
  parcial,

  /// No cut command; only the configured feed is sent.
  nenhum,
}

/// Printer-dependent settings for ESC/POS output.
///
/// The default, [PerfilImpressora.padrao], matches a generic 80 mm
/// ESC/POS thermal printer: 48 columns in Font A, 64 in condensed
/// Font B, native QR Code and a full cut. Override the fields for a
/// specific device; named presets are added only when the values have
/// been confirmed on that model.
class PerfilImpressora {
  const PerfilImpressora({
    this.colunasNormal = 48,
    this.colunasCondensada = 64,
    this.condensado = true,
    this.modoQr = ModoQr.nativo,
    this.qrModulo = 4,
    this.corte = TipoCorte.total,
    this.linhasEntreCupons = 4,
  });

  /// Generic 80 mm ESC/POS printer (Elgin, Bematech, Daruma, Tanca,
  /// Control iD, Sweda, Epson and others in ESC/POS mode).
  static const padrao = PerfilImpressora();

  /// Columns in Font A (normal).
  final int colunasNormal;

  /// Columns in Font B (condensed). Used when [condensado] is true.
  final int colunasCondensada;

  /// When true, the body is printed in Font B.
  final bool condensado;

  /// Native `GS ( k` or a raster image.
  final ModoQr modoQr;

  /// Module size for a native QR, or pixels per module for a raster QR
  /// (1–16, default 4).
  final int qrModulo;

  final TipoCorte corte;

  /// Blank lines fed before the cut (or at the end, if there is no cut).
  final int linhasEntreCupons;

  /// Columns used for the body text.
  int get colunasTexto => condensado ? colunasCondensada : colunasNormal;

  /// Columns available when Font B is also printed double-width.
  int get colunasExpandidaCondensada => colunasCondensada ~/ 2;

  /// Columns available when Font A is printed double-width.
  int get colunasExpandidaNormal => colunasNormal ~/ 2;

  int get qrModuloLimitado => qrModulo.clamp(1, 16);
}
