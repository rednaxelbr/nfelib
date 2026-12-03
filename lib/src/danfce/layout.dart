// Copyright (c) 2026, Rednaxel Informática Ltda. Please see the AUTHORS
// file for details. All rights reserved. Use of this source code is governed
// by a BSD-style license that can be found in the LICENSE file.

import 'documento.dart';
import 'modelo.dart';
import 'opcoes.dart';
import 'texto.dart';

/// Builds the DANFCe receipt as a [DocumentoDanfce], following the
/// official NFC-e thermal-coupon layout: issuer header, title, items,
/// totals, payments, access key, consumer, identification, protocol,
/// fiscal warnings, QR Code, complementary info, Lei 12.741 taxes and
/// footer.
DocumentoDanfce montarDanfce(DanfceNfce nota, [DanfceOpcoes? opcoes]) {
  final opt = opcoes ?? const DanfceOpcoes();
  final b = _Buf(opt);
  b.reset();
  _cabecalho(b, nota);
  _titulo(b);
  _avisos(b, nota, destaque: '=');
  if (opt.imprimirItens) _itens(b, nota);
  _totais(b, nota);
  _pagamentos(b, nota);
  _consultaChave(b, nota);
  _consumidor(b, nota);
  _identificacao(b, nota);
  _mensagemFiscal(b, nota);
  _avisos(b, nota, destaque: ' ');
  _qr(b, nota);
  _complementares(b, nota);
  _tributos(b, nota);
  _rodape(b);
  return b.fechar();
}

class _Buf {
  _Buf(this.opt);

  final DanfceOpcoes opt;
  final List<InstrucaoImpressao> _inst = [];

  int get col => opt.colunasTexto;
  bool get cond => opt.condensado;

  void reset() => _inst.add(const InstrucaoReset());

  void avanco(int n) {
    if (n > 0) _inst.add(InstrucaoAvanco(n));
  }

  void corte() => _inst.add(const InstrucaoCorte());

  void qr(String dados) {
    _inst.add(InstrucaoQr(
      dados,
      modulo: opt.qrModulo.clamp(1, 16),
      correcao: 0,
    ));
  }

  void linha(
    String texto, {
    Alinhamento alinhamento = Alinhamento.esquerda,
    bool negrito = false,
    bool larguraDupla = false,
    bool alturaDupla = false,
    bool? condensado,
    bool quebrar = false,
    int? colunas,
  }) {
    final ascii = semAcentos(texto);
    final c = condensado ?? cond;
    final largura = colunas ?? col;
    if (quebrar) {
      for (final l in quebrarTexto(ascii, largura)) {
        _inst.add(InstrucaoTexto.simples(
          l,
          alinhamento: alinhamento,
          condensado: c,
          negrito: negrito,
          larguraDupla: larguraDupla,
          alturaDupla: alturaDupla,
        ));
      }
      return;
    }
    _inst.add(InstrucaoTexto.simples(
      ascii,
      alinhamento: alinhamento,
      condensado: c,
      negrito: negrito,
      larguraDupla: larguraDupla,
      alturaDupla: alturaDupla,
    ));
  }

  void centro(String texto, {bool negrito = false, bool quebrar = true}) {
    linha(
      texto,
      alinhamento: Alinhamento.centro,
      negrito: negrito,
      quebrar: quebrar,
    );
  }

  void justificada(String modelo) {
    linha(justificar(semAcentos(modelo), col));
  }

  void mista(
    List<Trecho> trechos, {
    Alinhamento alinhamento = Alinhamento.centro,
    bool negrito = false,
    bool quebrar = true,
  }) {
    final dobrados = [
      for (final t in trechos) Trecho(semAcentos(t.texto), negrito: t.negrito),
    ];
    if (!quebrar) {
      _inst.add(InstrucaoTexto(
        trechos: dobrados,
        alinhamento: alinhamento,
        condensado: cond,
        negrito: negrito,
      ));
      return;
    }
    final cheio = dobrados.map((t) => t.texto).join();
    final linhasTxt = quebrarTexto(cheio, col);
    var cursor = 0;
    for (final l in linhasTxt) {
      _inst.add(InstrucaoTexto(
        trechos: _recortar(dobrados, cursor, l.length),
        alinhamento: alinhamento,
        condensado: cond,
        negrito: negrito,
      ));
      cursor += l.length;
      // quebrarTexto drops the break character; skip it in the source if needed.
      // Our folded text has no mid-line breaks here.
    }
  }

  DocumentoDanfce fechar() => DocumentoDanfce(List.unmodifiable(_inst));
}

List<Trecho> _recortar(List<Trecho> origem, int inicio, int tamanho) {
  final out = <Trecho>[];
  var pos = 0;
  final fim = inicio + tamanho;
  for (final t in origem) {
    final a = pos;
    final b = pos + t.texto.length;
    pos = b;
    if (b <= inicio || a >= fim) continue;
    final de = inicio > a ? inicio - a : 0;
    final ate = fim < b ? fim - a : t.texto.length;
    out.add(Trecho(t.texto.substring(de, ate), negrito: t.negrito));
  }
  if (out.isEmpty) out.add(const Trecho(''));
  return out;
}

void _cabecalho(_Buf b, DanfceNfce nota) {
  final e = nota.emitente;
  final doc = e.cnpj.isNotEmpty ? formatarCnpj(e.cnpj) : formatarCpf(e.cpf);
  b.mista([
    Trecho('CNPJ: $doc '),
    Trecho(e.xNome, negrito: true),
  ]);

  final endereco = '${e.xLgr.trim()}, ${e.nro.trim()} ${e.xCpl.trim()} '
      '${e.xBairro.trim()} ${e.xMun.trim()}-${e.uf.trim()} '
      '${formatarCep(e.cep)}';
  b.centro(endereco);

  final ie = formatarIe(e.ie, e.uf);
  if (e.fone.trim().isNotEmpty) {
    b.mista([
      const Trecho('Fone:'),
      Trecho(formatarFone(e.fone), negrito: true),
      Trecho(' I.E.:$ie'),
    ]);
  } else {
    b.centro('I.E.: $ie');
  }
}

void _titulo(_Buf b) {
  b.centro(
    'Documento Auxiliar da Nota Fiscal de Consumidor Eletrônica',
    negrito: true,
  );
}

void _avisos(_Buf b, DanfceNfce nota, {required String destaque}) {
  if (nota.homologacao) {
    b.centro(
      'EMITIDA EM AMBIENTE DE HOMOLOGAÇÃO - SEM VALOR FISCAL',
      negrito: true,
    );
  }
  if (nota.contingencia && !nota.temProtocolo) {
    b.linha(
      'EMITIDA EM CONTINGÊNCIA',
      alinhamento: Alinhamento.centro,
      negrito: true,
      larguraDupla: true,
      condensado: false,
      quebrar: true,
      colunas: b.opt.colunasExpandidaNormal,
    );
    b.linha(
      centralizar(' Pendente de autorização ', b.col, destaque),
      negrito: true,
    );
  }
}

void _itens(_Buf b, DanfceNfce nota) {
  b.justificada('#|Código|Descrição|Qtde|Un|Valor unit.|Valor total');
  for (final item in nota.itens) {
    final desc = _descricaoItem(item);
    final qtd = formatarQuantidade(item.qCom);
    final unit = formatarDinheiro(item.vUnCom);
    final total = formatarDinheiro(item.vProd);
    final indice = zeros(item.nItem, 3);
    final codigo = item.cProd.trim();

    if (b.opt.itemEmUmaLinha) {
      const marca = '[DesProd]';
      final molde = '$indice $codigo $marca $qtd ${item.uCom.trim()} X '
          '$unit $total';
      var nTam = b.col - semAcentos(molde).length + marca.length;
      if (nTam < 0) nTam = 0;
      final partes = desc.split('\n');
      final principal = partes.first;
      final ascii = semAcentos(principal);
      final usada = ascii.length > nTam ? ascii.substring(0, nTam) : ascii;
      final campo = preencherDireita(usada, nTam);
      b.linha(molde.replaceFirst(marca, campo));
      if (partes.length > 1) {
        final resto = partes.sublist(1).join(' ');
        // Indent at the description column: after "001 codigo ".
        final indent = '$indice $codigo '.length;
        b.linha('${' ' * indent}${semAcentos(resto)}');
      }
    } else {
      b.linha(semAcentos('$indice $codigo $desc'), quebrar: true);
      if (b.col >= 48) {
        final molde = '${preencherDireita(qtd, 15)} '
            '${preencherDireita(item.uCom.trim(), 6)} X '
            '${preencherDireita(unit, 13)}|$total';
        b.justificada(molde);
      } else {
        b.justificada('$qtd|${item.uCom.trim()} X $unit|$total');
      }
    }

    if (b.opt.descontoAcrescimoItem) {
      final descItem = item.desconto(b.opt.icmsDesoneradoComoDesconto);
      final acres = item.acrescimo(b.opt.icmsDesoneradoComoDesconto);
      final liq = item.liquido(b.opt.icmsDesoneradoComoDesconto);
      if (descItem > 0) {
        final negativo = preencherEsquerda(
          formatarDinheiro(-descItem),
          15,
        );
        final comLiq = (acres + item.vFrete > 0)
            ? 'Desconto $negativo'
            : 'Desconto $negativo|${formatarDinheiro(liq)}';
        b.justificada(comLiq);
      }
      if (item.vFrete > 0) {
        final v =
            preencherEsquerda(formatarDinheiro(item.vFrete, sinal: '+'), 15);
        final comLiq =
            acres > 0 ? 'Frete $v' : 'Frete $v|${formatarDinheiro(liq)}';
        b.justificada(comLiq);
      }
      if (acres > 0) {
        final v = preencherEsquerda(formatarDinheiro(acres, sinal: '+'), 15);
        b.justificada('Acréscimo $v|${formatarDinheiro(liq)}');
      }
    }
  }
}

String _descricaoItem(ItemDanfce item) {
  final base = item.xProd.trim();
  final ad = item.infAdProd.trim();
  if (ad.isEmpty) return base;
  return '$base\n$ad';
}

void _totais(_Buf b, DanfceNfce nota) {
  final sufixo = b.opt.descontoAcrescimoItem ? ' total' : '';
  final desconto =
      nota.vDesc + (b.opt.icmsDesoneradoComoDesconto ? nota.vICMSDeson : 0);
  final acrescimo = nota.vOutro + nota.vSeg;
  final mostraPagar = desconto > 0 || acrescimo > 0 || nota.vFrete > 0;
  final valorItens = nota.vProd + nota.vServ;

  b.justificada(
    'Qtde. total de itens|${zeros(nota.itens.length, 3)}',
  );

  void valorExpandido(String rotulo, int centavos) {
    b.linha(
      justificar(
        semAcentos('$rotulo|${formatarDinheiro(centavos)}'),
        b.opt.colunasExpandidaCondensada,
      ),
      larguraDupla: true,
    );
  }

  if (mostraPagar) {
    b.justificada('Valor total R\$|${formatarDinheiro(valorItens)}');
  } else {
    valorExpandido('Valor total R\$', valorItens);
  }

  if (desconto > 0) {
    b.justificada(
      'Desconto$sufixo|${formatarDinheiro(-desconto)}',
    );
  }
  if (acrescimo > 0) {
    b.justificada(
      'Acréscimo$sufixo|${formatarDinheiro(acrescimo, sinal: '+')}',
    );
  }
  if (nota.vFrete > 0) {
    b.justificada(
      'Frete$sufixo|${formatarDinheiro(nota.vFrete, sinal: '+')}',
    );
  }
  if (mostraPagar) {
    valorExpandido('Valor a Pagar R\$', nota.vNF);
  }
}

void _pagamentos(_Buf b, DanfceNfce nota) {
  b.justificada('FORMA DE PAGAMENTO | VALOR PAGO R\$');
  for (final pag in nota.pagamentos) {
    b.justificada(
      '${descricaoPagamento(pag)}|${formatarDinheiro(pag.vPag)}',
    );
  }
  if (nota.vTroco > 0) {
    b.justificada('Troco R\$|${formatarDinheiro(nota.vTroco)}');
  }
}

void _consultaChave(_Buf b, DanfceNfce nota) {
  b.centro('Consulte pela Chave de Acesso em', negrito: true);
  final url = b.opt.urlConsulta ?? nota.urlChave;
  if (url != null && url.isNotEmpty) {
    b.centro(url);
  }
  if (nota.chave.isNotEmpty) {
    b.centro(nota.chave, quebrar: true);
  }
}

void _consumidor(_Buf b, DanfceNfce nota) {
  final d = nota.destinatario;
  if (d == null || !d.identificado) {
    b.centro('CONSUMIDOR NÃO IDENTIFICADO');
    return;
  }
  late final String rotulo;
  if (d.idEstrangeiro.isNotEmpty) {
    rotulo = 'CONSUMIDOR - Id. Estrangeiro ${d.idEstrangeiro}';
  } else if (d.cnpj.isNotEmpty) {
    rotulo = 'CONSUMIDOR - CNPJ ${formatarCnpj(d.cnpj)}';
  } else {
    rotulo = 'CONSUMIDOR - CPF ${formatarCpf(d.cpf)}';
  }
  b.centro(rotulo, negrito: true);
  if (d.xNome.trim().isNotEmpty) {
    b.centro(d.xNome);
  }
  final end = [
    d.xLgr.trim(),
    if (d.xLgr.trim().isNotEmpty) d.nro.trim(),
    d.xCpl.trim(),
    d.xBairro.trim(),
    d.xMun.trim(),
    d.uf.trim(),
  ].where((s) => s.isNotEmpty).join(' ');
  if (end.isNotEmpty) b.centro(end);
}

void _identificacao(_Buf b, DanfceNfce nota) {
  final numero = zeros(nota.numero, 9);
  final serie = zeros(nota.serie, 3);
  final quando = formatarDataHora(nota.dhEmi);
  var ident = 'NFC-e nº $numero Série $serie';
  if (quando != null) ident = '$ident $quando';
  final via = !nota.temProtocolo
      ? (b.opt.viaConsumidor ? ' Via Consumidor' : ' Via Empresa')
      : '';
  b.mista([
    Trecho(ident, negrito: true),
    if (via.isNotEmpty) Trecho(via),
  ]);

  // Protocol block: omitted only for offline emission without a protocol.
  if (!nota.emissaoOffline || nota.temProtocolo) {
    final prot = nota.nProt?.trim() ?? '';
    b.mista([
      const Trecho('Protocolo de Autorização:', negrito: true),
      Trecho(' $prot'),
    ]);
    final data = formatarDataHora(nota.dhRecbto);
    if (data != null) {
      b.mista([
        const Trecho('Data de Autorização', negrito: true),
        Trecho(' $data'),
      ]);
    }
  }
}

void _mensagemFiscal(_Buf b, DanfceNfce nota) {
  final fisco = nota.infAdFisco?.trim();
  if (fisco != null && fisco.isNotEmpty) {
    b.linha(quebrasLinhaInfAdic(fisco), quebrar: true);
  }
  final msg = nota.xMsg?.trim();
  if (msg != null && msg.isNotEmpty) {
    b.linha(msg, quebrar: true);
  }
}

void _qr(_Buf b, DanfceNfce nota) {
  final dados = nota.qrCode?.trim() ?? '';
  if (dados.isNotEmpty) b.qr(dados);
}

void _complementares(_Buf b, DanfceNfce nota) {
  if (b.opt.imprimirObsCont) {
    for (final obs in nota.obsCont) {
      final linha = quebrasLinhaInfAdic('${obs.xCampo}: ${obs.xTexto}');
      b.linha(linha, quebrar: true);
    }
  }
  final cpl = nota.infCpl?.trim();
  if (cpl != null && cpl.isNotEmpty) {
    b.linha(quebrasLinhaInfAdic(cpl), quebrar: true);
  }
  final ent = nota.entrega;
  if (ent != null) {
    b.linha('INFORMAÇÕES SOBRE A ENTREGA');
    if (ent.xNome.trim().isNotEmpty) b.linha(ent.xNome, quebrar: true);
    final end = [
      ent.xLgr.trim(),
      if (ent.xLgr.trim().isNotEmpty) ent.nro.trim(),
      ent.xCpl.trim(),
      ent.xBairro.trim(),
      ent.xMun.trim(),
      ent.uf.trim(),
    ].where((s) => s.isNotEmpty).join(' ');
    if (end.isNotEmpty) b.linha(end, quebrar: true);
  }
}

void _tributos(_Buf b, DanfceNfce nota) {
  switch (b.opt.tributos) {
    case TributosDanfce.nenhum:
      return;
    case TributosDanfce.separados:
      final fed = b.opt.vTribFed;
      final est = b.opt.vTribEst;
      final mun = b.opt.vTribMun;
      final total = fed + est + mun;
      if (total <= 0) return;
      b.linha(
        'Tributos Incidentes Lei Federal 12.741/12 - Total R\$ '
        '${formatarDinheiro(total)} Federal R\$ ${formatarDinheiro(fed)} '
        'Estadual R\$ ${formatarDinheiro(est)} Municipal R\$ '
        '${formatarDinheiro(mun)}',
        quebrar: true,
      );
    case TributosDanfce.total:
      if (nota.vTotTrib <= 0) return;
      b.linha(
        'Tributos Totais Incidentes(Lei Federal 12.741/12): R\$ '
        '${formatarDinheiro(nota.vTotTrib)}',
        quebrar: true,
      );
  }
}

void _rodape(_Buf b) {
  if (b.opt.sistema.trim().isNotEmpty) {
    b.centro(b.opt.sistema);
  }
  if (b.opt.site.trim().isNotEmpty) {
    b.centro(b.opt.site);
  }
  b.avanco(b.opt.linhasEntreCupons);
  b.corte();
}
