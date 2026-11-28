// Copyright (c) 2026, Rednaxel Informática Ltda. Please see the AUTHORS
// file for details. All rights reserved. Use of this source code is governed
// by a BSD-style license that can be found in the LICENSE file.

import 'package:xml/xml.dart';

import 'texto.dart';

/// NFC-e data needed to print a DANFCe, loaded from an authorized
/// `nfeProc` or from a signed `NFe` that still has no protocol
/// (offline contingency).
class DanfceNfce {
  const DanfceNfce({
    required this.chave,
    required this.homologacao,
    required this.tpEmis,
    required this.emitente,
    required this.itens,
    required this.vProd,
    required this.vServ,
    required this.vDesc,
    required this.vOutro,
    required this.vSeg,
    required this.vFrete,
    required this.vNF,
    required this.vICMSDeson,
    required this.vTotTrib,
    required this.pagamentos,
    required this.vTroco,
    required this.numero,
    required this.serie,
    this.destinatario,
    this.entrega,
    this.urlChave,
    this.qrCode,
    this.dhEmi,
    this.nProt,
    this.dhRecbto,
    this.xMsg,
    this.infAdFisco,
    this.infCpl,
    this.obsCont = const [],
  });

  final String chave;
  final bool homologacao;

  /// Emission type from `ide/tpEmis`: 1 normal, 9 offline, other values
  /// are also treated as contingency.
  final int tpEmis;
  final EmitenteDanfce emitente;
  final DestinatarioDanfce? destinatario;
  final EntregaDanfce? entrega;
  final List<ItemDanfce> itens;

  /// Amounts in integer cents.
  final int vProd;
  final int vServ;
  final int vDesc;
  final int vOutro;
  final int vSeg;
  final int vFrete;
  final int vNF;
  final int vICMSDeson;
  final int vTotTrib;
  final List<PagamentoDanfce> pagamentos;
  final int vTroco;
  final String? urlChave;
  final String? qrCode;
  final int numero;
  final int serie;
  final String? dhEmi;
  final String? nProt;
  final String? dhRecbto;
  final String? xMsg;
  final String? infAdFisco;
  final String? infCpl;
  final List<ObsContribuinte> obsCont;

  bool get contingencia => tpEmis != 1;
  bool get emissaoOffline => tpEmis == 9;
  bool get temProtocolo => nProt != null && nProt!.isNotEmpty && nProt != '0';

  /// Reads [xml] (`nfeProc` or `NFe`). Throws [FormatException] if the
  /// document has no `infNFe`.
  factory DanfceNfce.fromXml(String xml) {
    final doc = XmlDocument.parse(xml);
    final infNFe = _primeiro(doc, 'infNFe');
    if (infNFe == null) {
      throw const FormatException('XML inválido ou NFC-e mal formada');
    }

    final ide = _filho(infNFe, 'ide');
    final emit = _filho(infNFe, 'emit');
    final dest = _filho(infNFe, 'dest');
    final total = _filho(_filho(infNFe, 'total'), 'ICMSTot');
    final issqn = _filho(_filho(infNFe, 'total'), 'ISSQNtot');
    final pag = _filho(infNFe, 'pag');
    final infAdic = _filho(infNFe, 'infAdic');
    final infProt = _primeiro(doc, 'infProt');
    final supl = _primeiro(doc, 'infNFeSupl');

    final id = infNFe.getAttribute('Id') ?? '';
    final chave = (_texto(infProt, 'chNFe').isNotEmpty
            ? _texto(infProt, 'chNFe')
            : id.replaceFirst(RegExp(r'^NFe'), ''))
        .replaceAll(RegExp(r'\s+'), '');

    final tpAmb = _textoOu(infProt, 'tpAmb', fallback: _texto(ide, 'tpAmb'));
    final tpEmis = int.tryParse(_texto(ide, 'tpEmis')) ?? 1;

    final ender = _filho(emit, 'enderEmit');
    final emitente = EmitenteDanfce(
      xNome: _texto(emit, 'xNome'),
      xFant: _texto(emit, 'xFant'),
      cnpj: _texto(emit, 'CNPJ'),
      cpf: _texto(emit, 'CPF'),
      ie: _texto(emit, 'IE'),
      xLgr: _texto(ender, 'xLgr'),
      nro: _texto(ender, 'nro'),
      xCpl: _texto(ender, 'xCpl'),
      xBairro: _texto(ender, 'xBairro'),
      xMun: _texto(ender, 'xMun'),
      uf: _texto(ender, 'UF'),
      cep: _texto(ender, 'CEP'),
      fone: _texto(ender, 'fone'),
    );

    DestinatarioDanfce? destinatario;
    if (dest != null) {
      final enderDest = _filho(dest, 'enderDest');
      destinatario = DestinatarioDanfce(
        xNome: _texto(dest, 'xNome'),
        cnpj: _texto(dest, 'CNPJ'),
        cpf: _texto(dest, 'CPF'),
        idEstrangeiro: _texto(dest, 'idEstrangeiro'),
        xLgr: _texto(enderDest, 'xLgr'),
        nro: _texto(enderDest, 'nro'),
        xCpl: _texto(enderDest, 'xCpl'),
        xBairro: _texto(enderDest, 'xBairro'),
        xMun: _texto(enderDest, 'xMun'),
        uf: _texto(enderDest, 'UF'),
      );
    }

    EntregaDanfce? entrega;
    final ent = _filho(infNFe, 'entrega');
    if (ent != null && _texto(ent, 'xLgr').isNotEmpty) {
      entrega = EntregaDanfce(
        xNome: _texto(ent, 'xNome'),
        xLgr: _texto(ent, 'xLgr'),
        nro: _texto(ent, 'nro'),
        xCpl: _texto(ent, 'xCpl'),
        xBairro: _texto(ent, 'xBairro'),
        xMun: _texto(ent, 'xMun'),
        uf: _texto(ent, 'UF'),
      );
    }

    final itens = <ItemDanfce>[];
    var idx = 0;
    for (final det in infNFe.childElements.where((e) => e.localName == 'det')) {
      idx++;
      final prod = _filho(det, 'prod');
      final nItem = int.tryParse(det.getAttribute('nItem') ?? '') ?? idx;
      itens.add(ItemDanfce(
        nItem: nItem,
        cProd: _texto(prod, 'cProd'),
        xProd: _texto(prod, 'xProd'),
        infAdProd: _texto(det, 'infAdProd'),
        qCom: _texto(prod, 'qCom'),
        uCom: _texto(prod, 'uCom'),
        vUnCom: centavosDe(_texto(prod, 'vUnCom')),
        vProd: centavosDe(_texto(prod, 'vProd')),
        vDesc: centavosDe(_texto(prod, 'vDesc')),
        vFrete: centavosDe(_texto(prod, 'vFrete')),
        vSeg: centavosDe(_texto(prod, 'vSeg')),
        vOutro: centavosDe(_texto(prod, 'vOutro')),
        vICMSDeson: centavosDe(
          _texto(_filho(_filho(det, 'imposto'), 'ICMS'), 'vICMSDeson'),
        ),
      ));
    }

    final pagamentos = <PagamentoDanfce>[];
    if (pag != null) {
      for (final detPag
          in pag.childElements.where((e) => e.localName == 'detPag')) {
        pagamentos.add(PagamentoDanfce(
          tPag: _texto(detPag, 'tPag'),
          xPag: _texto(detPag, 'xPag'),
          tBand: _texto(detPag, 'tBand'),
          vPag: centavosDe(_texto(detPag, 'vPag')),
        ));
      }
    }

    final obsCont = <ObsContribuinte>[];
    if (infAdic != null) {
      for (final obs
          in infAdic.childElements.where((e) => e.localName == 'obsCont')) {
        obsCont.add(ObsContribuinte(
          xCampo: obs.getAttribute('xCampo') ?? _texto(obs, 'xCampo'),
          xTexto: _texto(obs, 'xTexto'),
        ));
      }
    }

    return DanfceNfce(
      chave: chave,
      homologacao: tpAmb == '2',
      tpEmis: tpEmis,
      emitente: emitente,
      destinatario: destinatario,
      entrega: entrega,
      itens: itens,
      vProd: centavosDe(_texto(total, 'vProd')),
      vServ: centavosDe(_texto(issqn, 'vServ')),
      vDesc: centavosDe(_texto(total, 'vDesc')),
      vOutro: centavosDe(_texto(total, 'vOutro')),
      vSeg: centavosDe(_texto(total, 'vSeg')),
      vFrete: centavosDe(_texto(total, 'vFrete')),
      vNF: centavosDe(_texto(total, 'vNF')),
      vICMSDeson: centavosDe(_texto(total, 'vICMSDeson')),
      vTotTrib: centavosDe(_texto(total, 'vTotTrib')),
      pagamentos: pagamentos,
      vTroco: centavosDe(_texto(pag, 'vTroco')),
      urlChave: _vazioParaNulo(_texto(supl, 'urlChave')),
      qrCode: _vazioParaNulo(_texto(supl, 'qrCode')),
      numero: int.tryParse(_texto(ide, 'nNF')) ?? 0,
      serie: int.tryParse(_texto(ide, 'serie')) ?? 0,
      dhEmi: _vazioParaNulo(_texto(ide, 'dhEmi').isNotEmpty
          ? _texto(ide, 'dhEmi')
          : _texto(ide, 'dEmi')),
      nProt: _vazioParaNulo(_texto(infProt, 'nProt')),
      dhRecbto: _vazioParaNulo(_texto(infProt, 'dhRecbto')),
      xMsg: _vazioParaNulo(_texto(infProt, 'xMsg')),
      infAdFisco: _vazioParaNulo(_texto(infAdic, 'infAdFisco')),
      infCpl: _vazioParaNulo(_texto(infAdic, 'infCpl')),
      obsCont: obsCont,
    );
  }
}

class EmitenteDanfce {
  const EmitenteDanfce({
    required this.xNome,
    required this.xFant,
    required this.cnpj,
    required this.cpf,
    required this.ie,
    required this.xLgr,
    required this.nro,
    required this.xCpl,
    required this.xBairro,
    required this.xMun,
    required this.uf,
    required this.cep,
    required this.fone,
  });

  final String xNome;
  final String xFant;
  final String cnpj;
  final String cpf;
  final String ie;
  final String xLgr;
  final String nro;
  final String xCpl;
  final String xBairro;
  final String xMun;
  final String uf;
  final String cep;
  final String fone;

  String get cnpjOuCpf => cnpj.isNotEmpty ? cnpj : cpf;
}

class DestinatarioDanfce {
  const DestinatarioDanfce({
    required this.xNome,
    required this.cnpj,
    required this.cpf,
    required this.idEstrangeiro,
    required this.xLgr,
    required this.nro,
    required this.xCpl,
    required this.xBairro,
    required this.xMun,
    required this.uf,
  });

  final String xNome;
  final String cnpj;
  final String cpf;
  final String idEstrangeiro;
  final String xLgr;
  final String nro;
  final String xCpl;
  final String xBairro;
  final String xMun;
  final String uf;

  bool get identificado =>
      cnpj.isNotEmpty || cpf.isNotEmpty || idEstrangeiro.isNotEmpty;
}

class EntregaDanfce {
  const EntregaDanfce({
    required this.xNome,
    required this.xLgr,
    required this.nro,
    required this.xCpl,
    required this.xBairro,
    required this.xMun,
    required this.uf,
  });

  final String xNome;
  final String xLgr;
  final String nro;
  final String xCpl;
  final String xBairro;
  final String xMun;
  final String uf;
}

class ItemDanfce {
  const ItemDanfce({
    required this.nItem,
    required this.cProd,
    required this.xProd,
    required this.infAdProd,
    required this.qCom,
    required this.uCom,
    required this.vUnCom,
    required this.vProd,
    required this.vDesc,
    required this.vFrete,
    required this.vSeg,
    required this.vOutro,
    required this.vICMSDeson,
  });

  final int nItem;
  final String cProd;
  final String xProd;
  final String infAdProd;
  final String qCom;
  final String uCom;
  final int vUnCom;
  final int vProd;
  final int vDesc;
  final int vFrete;
  final int vSeg;
  final int vOutro;
  final int vICMSDeson;

  int acrescimo(bool icmsDesoneradoComoDesconto) => vSeg + vOutro;

  int desconto(bool icmsDesoneradoComoDesconto) =>
      vDesc + (icmsDesoneradoComoDesconto ? vICMSDeson : 0);

  int liquido(bool icmsDesoneradoComoDesconto) =>
      vProd - desconto(icmsDesoneradoComoDesconto) + vOutro + vFrete + vSeg;
}

class PagamentoDanfce {
  const PagamentoDanfce({
    required this.tPag,
    required this.xPag,
    required this.tBand,
    required this.vPag,
  });

  final String tPag;
  final String xPag;
  final String tBand;
  final int vPag;
}

class ObsContribuinte {
  const ObsContribuinte({required this.xCampo, required this.xTexto});

  final String xCampo;
  final String xTexto;
}

/// Official payment descriptions used on the NFC-e receipt, keyed by `tPag`.
String descricaoFormaPagamento(String tPag, [String xPag = '']) {
  final codigo = tPag.padLeft(2, '0');
  if (codigo == '99' && xPag.trim().isNotEmpty) return xPag.trim();
  const nomes = <String, String>{
    '01': 'Dinheiro',
    '02': 'Cheque',
    '03': 'Cartão de Crédito',
    '04': 'Cartão de Débito',
    '05': 'Cartão da Loja (Private Label)',
    '10': 'Vale Alimentação',
    '11': 'Vale Refeição',
    '12': 'Vale Presente',
    '13': 'Vale Combustível',
    '14': 'Duplicata Mercantil',
    '15': 'Boleto Bancário',
    '16': 'Deposito Bancário',
    '17': 'PIX - Dinâmico',
    '18': 'Transferência Bancária',
    '19': 'Programa Fidelidade',
    '20': 'PIX - Estático',
    '21': 'Crédito em Loja',
    '22': 'Falha de hardware do sistema emissor',
    '23': 'PIX - Automatico',
    '24': 'TEF - Book Transfer',
    '90': 'Sem Pagamento',
    '91': 'Pagamento Posterior',
    '98': 'Regime Especial NFF',
    '99': 'Outro',
  };
  return nomes[codigo] ?? tPag;
}

/// Card brand descriptions keyed by `tBand`.
String descricaoBandeira(String tBand) {
  final codigo = tBand.padLeft(2, '0');
  const nomes = <String, String>{
    '01': 'Visa',
    '02': 'MasterCard',
    '03': 'AmericanExpress',
    '04': 'Sorocred',
    '05': 'Diners Club',
    '06': 'Elo',
    '07': 'Hipercard',
    '08': 'Aura',
    '09': 'Cabal',
    '10': 'Alelo',
    '11': 'BanesCard',
    '12': 'CalCard',
    '13': 'Credz',
    '14': 'Discover',
    '15': 'GoodCard',
    '16': 'GreenCard',
    '17': 'Hiper',
    '18': 'JcB',
    '19': 'Mais',
    '20': 'MaxVan',
    '21': 'Policard',
    '22': 'RedeCompras',
    '23': 'Sodexo',
    '24': 'ValeCard',
    '25': 'Verocheque',
    '26': 'VR',
    '27': 'Ticket',
    '99': 'Outros',
  };
  return nomes[codigo] ?? '';
}

String descricaoPagamento(PagamentoDanfce pag) {
  final tipo = descricaoFormaPagamento(pag.tPag, pag.xPag);
  final bandeira = descricaoBandeira(pag.tBand);
  final partes = <String>[
    if (tipo.isNotEmpty) tipo,
    if (bandeira.isNotEmpty) bandeira,
  ];
  return partes.join(' ');
}

XmlElement? _primeiro(XmlNode raiz, String local) {
  for (final e in raiz.descendantElements) {
    if (e.localName == local) return e;
  }
  return null;
}

XmlElement? _filho(XmlNode? pai, String local) {
  if (pai == null) return null;
  for (final e in pai.childElements) {
    if (e.localName == local) return e;
  }
  // Some groups (ICMS00, ICMS10, …) nest the field one level down.
  for (final e in pai.childElements) {
    final c = _filho(e, local);
    if (c != null) return c;
  }
  return null;
}

String _texto(XmlNode? pai, String local) {
  if (pai == null) return '';
  if (pai is XmlElement && pai.localName == local) {
    return pai.innerText.trim();
  }
  for (final e in pai.descendantElements) {
    if (e.localName == local) return e.innerText.trim();
  }
  return '';
}

String _textoOu(XmlNode? preferencial, String local,
    {required String fallback}) {
  final t = _texto(preferencial, local);
  return t.isNotEmpty ? t : fallback;
}

String? _vazioParaNulo(String s) => s.isEmpty ? null : s;
