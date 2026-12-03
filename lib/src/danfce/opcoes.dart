// Copyright (c) 2026, Rednaxel Informática Ltda. Please see the AUTHORS
// file for details. All rights reserved. Use of this source code is governed
// by a BSD-style license that can be found in the LICENSE file.

import 'perfil.dart';

/// How Lei 12.741 taxes are printed on the DANFCe.
enum TributosDanfce {
  /// Do not print the tax block.
  nenhum,

  /// A single total (vTotTrib from the XML).
  total,

  /// Federal, state and municipal amounts, supplied in [DanfceOpcoes].
  separados,
}

/// Print options for the DANFCe receipt. Defaults match a generic 80 mm
/// ESC/POS printer in condensed mode (64 columns), one item per line,
/// item discount lines on, and Lei 12.741 taxes printed separately.
class DanfceOpcoes {
  const DanfceOpcoes({
    this.perfil = PerfilImpressora.padrao,
    this.imprimirItens = true,
    this.itemEmUmaLinha = true,
    this.descontoAcrescimoItem = true,
    this.tributos = TributosDanfce.separados,
    this.vTribFed = 0,
    this.vTribEst = 0,
    this.vTribMun = 0,
    this.sistema = '',
    this.site = '',
    this.viaConsumidor = true,
    this.urlConsulta,
    this.icmsDesoneradoComoDesconto = false,
    this.imprimirObsCont = false,
  });

  /// Target printer: columns, QR mode and cut.
  final PerfilImpressora perfil;

  /// When false, the item list is omitted (a short receipt).
  final bool imprimirItens;

  /// When true, each item is packed on one line, truncating the
  /// description so quantities stay on the right.
  final bool itemEmUmaLinha;

  /// When true, per-item discount, freight and surcharge lines are
  /// printed, and total labels get the suffix " total".
  final bool descontoAcrescimoItem;

  final TributosDanfce tributos;

  /// Federal tax in cents (Lei 12.741), used with [TributosDanfce.separados].
  final int vTribFed;

  /// State tax in cents.
  final int vTribEst;

  /// Municipal tax in cents.
  final int vTribMun;

  /// Footer line, typically `Fonte: IBPT …  Aplicativo: …`.
  final String sistema;

  /// Second footer line, typically `Loja: … - Operador(a): …`.
  final String site;

  /// Label printed when the NFC-e has no protocol yet: "Via Consumidor"
  /// or "Via Empresa".
  final bool viaConsumidor;

  /// Overrides `urlChave` from the XML, when the SEFAZ URL must come
  /// from the issuer configuration.
  final String? urlConsulta;

  /// When true, vICMSDeson is added to the printed discount.
  final bool icmsDesoneradoComoDesconto;

  /// When true, prints `<obsCont>` (internal notes such as RNXABERTURA).
  /// Off by default: they stay in the XML only.
  final bool imprimirObsCont;

  int get colunasNormal => perfil.colunasNormal;
  bool get condensado => perfil.condensado;
  int get colunasTexto => perfil.colunasTexto;
  int get colunasExpandidaCondensada => perfil.colunasExpandidaCondensada;
  int get colunasExpandidaNormal => perfil.colunasExpandidaNormal;
  int get qrModulo => perfil.qrModuloLimitado;
  int get linhasEntreCupons => perfil.linhasEntreCupons;
}
