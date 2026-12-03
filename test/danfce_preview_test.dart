// Copyright (c) 2026, Rednaxel Informática Ltda. Please see the AUTHORS
// file for details. All rights reserved. Use of this source code is governed
// by a BSD-style license that can be found in the LICENSE file.

import 'dart:io';

import 'package:nfelib/nfelib.dart';
import 'package:test/test.dart';

const opcoes = DanfceOpcoes(
  sistema: 'Fonte: IBPT 2026.1  Aplicativo: Rednaxel 0.9.3',
  site: 'Loja: 0001 - Operador(a): 1 - Caixa Exemplo',
  vTribFed: 112,
  vTribEst: 85,
  vTribMun: 0,
);

String _xml(String nome) => File('test/fixtures/$nome.xml').readAsStringSync();

List<String> _golden(String nome) =>
    File('test/goldens/$nome.txt').readAsLinesSync();

DocumentoDanfce _doc(String nome) =>
    montarDanfce(DanfceNfce.fromXml(_xml(nome)), opcoes);

void main() {
  const casos = [
    'normal',
    'desconto',
    'homologacao',
    'contingencia',
    'cpf',
  ];

  for (final caso in casos) {
    test('preview $caso', () {
      final obtido = previewDanfce(_doc(caso));
      final esperado = _golden(caso);
      expect(
        obtido,
        equals(esperado),
        reason: 'preview $caso divergiu:\n${obtido.join('\n')}',
      );
    });
  }

  test('fromXml lê nfeProc e NFe sem protocolo', () {
    final normal = DanfceNfce.fromXml(_xml('normal'));
    expect(normal.chave, hasLength(44));
    expect(chaveNfeValida(normal.chave), isTrue);
    expect(normal.homologacao, isFalse);
    expect(normal.contingencia, isFalse);
    expect(normal.temProtocolo, isTrue);
    expect(normal.itens, hasLength(2));
    expect(normal.vNF, 1590);
    expect(normal.vTroco, 410);

    final off = DanfceNfce.fromXml(_xml('contingencia'));
    expect(off.emissaoOffline, isTrue);
    expect(off.temProtocolo, isFalse);
    expect(off.chave, hasLength(44));
    expect(chaveNfeValida(off.chave), isTrue);
  });

  test('cupom com desconto traz Valor a Pagar e desconto do item', () {
    final linhas = previewDanfce(_doc('desconto'));
    expect(linhas.where((l) => l.contains('Desconto')), isNotEmpty);
    expect(linhas.where((l) => l.contains('Valor a Pagar R\$')), isNotEmpty);
    expect(linhas.where((l) => l.contains('Valor total R\$')), isNotEmpty);
  });

  test('homologação e contingência imprimem os avisos fiscais', () {
    final hom = previewDanfce(_doc('homologacao')).join('\n');
    expect(
        hom, contains('EMITIDA EM AMBIENTE DE HOMOLOGACAO - SEM VALOR FISCAL'));

    final off = previewDanfce(_doc('contingencia'));
    final contingencia =
        off.where((l) => l.contains('EMITIDA EM CONTINGENCIA')).length;
    expect(contingencia, 2);
    expect(off.where((l) => l.contains('Pendente de autorizacao')).length, 2);
    expect(off.join('\n'), contains('Via Consumidor'));
  });

  test('consumidor com CPF e pagamento com bandeira', () {
    final linhas = previewDanfce(_doc('cpf'));
    expect(
      linhas.join('\n'),
      contains('CONSUMIDOR - CPF 123.456.789-09'),
    );
    expect(linhas.join('\n'), contains('CONSUMIDOR EXEMPLO'));
    expect(linhas.join('\n'), contains('Cartao de Credito Visa'));
  });

  test('infCpl trata ; e | como quebra de linha e preserva o espaçamento', () {
    const comprovante =
        '.....S.O.F.T.W.A.R.E.E.X.P.R.E.S.S....;SI                              Rede 5;MU               Codigo transacao: 200|Linha com pipe';
    final xml = _xml('normal').replaceFirst(
      '<infCpl>Volte sempre.</infCpl>',
      '<infCpl>$comprovante</infCpl>',
    );
    final linhas = previewDanfce(montarDanfce(DanfceNfce.fromXml(xml), opcoes));
    expect(linhas, contains('.....S.O.F.T.W.A.R.E.E.X.P.R.E.S.S....'));
    expect(linhas, contains('SI                              Rede 5'));
    expect(linhas, contains('MU               Codigo transacao: 200'));
    expect(linhas, contains('Linha com pipe'));
    expect(
      linhas.where((l) =>
          l.contains(';SI') || l.contains(';MU') || l.contains('|Linha')),
      isEmpty,
    );
  });

  String xmlComObsCont() => _xml('normal').replaceFirst(
        '      <infCpl>Volte sempre.</infCpl>',
        '      <obsCont xCampo="RNXABERTURA"><xTexto>42</xTexto></obsCont>\n'
            '      <obsCont xCampo="RNXSITEFMOD"><xTexto>0200.0</xTexto></obsCont>\n'
            '      <infCpl>Volte sempre.</infCpl>',
      );

  test('obsCont interno não é impresso por padrão', () {
    final linhas = previewDanfce(
        montarDanfce(DanfceNfce.fromXml(xmlComObsCont()), opcoes));
    expect(linhas.join('\n'), isNot(contains('RNXABERTURA')));
    expect(linhas.join('\n'), isNot(contains('RNXSITEFMOD')));
    expect(linhas.join('\n'), isNot(contains('0200.0')));
    expect(linhas, contains('Volte sempre.'));
  });

  test('obsCont é impresso quando imprimirObsCont é true', () {
    const comObs = DanfceOpcoes(
      sistema: 'Fonte: IBPT 2026.1  Aplicativo: Rednaxel 0.9.3',
      site: 'Loja: 0001 - Operador(a): 1 - Caixa Exemplo',
      vTribFed: 112,
      vTribEst: 85,
      vTribMun: 0,
      imprimirObsCont: true,
    );
    final linhas = previewDanfce(
        montarDanfce(DanfceNfce.fromXml(xmlComObsCont()), comObs));
    expect(linhas, contains('RNXABERTURA: 42'));
    expect(linhas, contains('RNXSITEFMOD: 0200.0'));
    expect(linhas, contains('Volte sempre.'));
  });
}
