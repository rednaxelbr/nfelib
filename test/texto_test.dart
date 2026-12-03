// Copyright (c) 2026, Rednaxel Informática Ltda. Please see the AUTHORS
// file for details. All rights reserved. Use of this source code is governed
// by a BSD-style license that can be found in the LICENSE file.

import 'package:nfelib/src/danfce/texto.dart';
import 'package:test/test.dart';

void main() {
  test('semAcentos dobra letras e troca o resto fora do ASCII por espaço', () {
    expect(semAcentos('AÇÃO nº 1'), 'ACAO n  1');
    expect(semAcentos('Cidade Exemplo'), 'Cidade Exemplo');
  });

  test('justificar com um separador alinha esquerda e direita', () {
    expect(justificar('A|B', 5), 'A   B');
    expect(
        justificar('Qtde. total de itens|003', 24), 'Qtde. total de itens 003');
  });

  test('centralizar põe o resto à direita quando a largura é ímpar', () {
    expect(centralizar('X', 5, '='), '==X==');
    expect(centralizar('XY', 5, '='), '=XY==');
  });

  test('centavosDe e formatarDinheiro', () {
    expect(centavosDe('15.90'), 1590);
    expect(centavosDe('1.5'), 150);
    expect(centavosDe('-2.00'), -200);
    expect(formatarDinheiro(123456), '1.234,56');
    expect(formatarDinheiro(-200), '-2,00');
    expect(formatarDinheiro(200, sinal: '+'), '+2,00');
  });

  test('formatarQuantidade omite decimais inteiros', () {
    expect(formatarQuantidade('2'), '2');
    expect(formatarQuantidade('2.0000'), '2');
    expect(formatarQuantidade('1.5'), '1,50');
  });

  test('quebrasLinhaInfAdic troca ; e | por quebra e preserva o espaçamento',
      () {
    const bruto =
        '.....S.O.F.T.W.A.R.E.E.X.P.R.E.S.S....;SI                              Rede 5;MU               Codigo transacao: 200|Linha com pipe';
    final texto = quebrasLinhaInfAdic(bruto);
    expect(texto.split('\n'), [
      '.....S.O.F.T.W.A.R.E.E.X.P.R.E.S.S....',
      'SI                              Rede 5',
      'MU               Codigo transacao: 200',
      'Linha com pipe',
    ]);
    expect(texto.contains(';'), isFalse);
    expect(quebrasLinhaInfAdic(''), '');
    expect(quebrasLinhaInfAdic('Volte sempre.'), 'Volte sempre.');
  });
}
