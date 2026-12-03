// Copyright (c) 2026, Rednaxel Informática Ltda. Please see the AUTHORS
// file for details. All rights reserved. Use of this source code is governed
// by a BSD-style license that can be found in the LICENSE file.

/// Folding of accented letters to ASCII, compatible with a thermal printer
/// that has no code page selected.
///
/// Latin letters lose the diacritic (ç→c, ã→a). Every other non-ASCII
/// character, including º and ª, becomes a space, so visible width is
/// preserved. ASCII punctuation and digits are kept.
String semAcentos(String texto) {
  if (texto.isEmpty) return texto;
  const pares = <String, String>{
    'À': 'A',
    'Á': 'A',
    'Â': 'A',
    'Ã': 'A',
    'Ä': 'A',
    'Å': 'A',
    'Æ': 'A',
    'à': 'a',
    'á': 'a',
    'â': 'a',
    'ã': 'a',
    'ä': 'a',
    'å': 'a',
    'æ': 'a',
    'Ç': 'C',
    'ç': 'c',
    'È': 'E',
    'É': 'E',
    'Ê': 'E',
    'Ë': 'E',
    'è': 'e',
    'é': 'e',
    'ê': 'e',
    'ë': 'e',
    'Ì': 'I',
    'Í': 'I',
    'Î': 'I',
    'Ï': 'I',
    'ì': 'i',
    'í': 'i',
    'î': 'i',
    'ï': 'i',
    'Ð': 'D',
    'ð': 'o',
    'Ñ': 'N',
    'ñ': 'n',
    'Ò': 'O',
    'Ó': 'O',
    'Ô': 'O',
    'Õ': 'O',
    'Ö': 'O',
    'ò': 'o',
    'ó': 'o',
    'ô': 'o',
    'õ': 'o',
    'ö': 'o',
    'Ø': '0',
    'ø': '0',
    'Ù': 'U',
    'Ú': 'U',
    'Û': 'U',
    'Ü': 'U',
    'ù': 'u',
    'ú': 'u',
    'û': 'u',
    'ü': 'u',
    'Ý': 'Y',
    'ý': 'y',
    'Ÿ': 'Y',
    'ÿ': 'y',
    'Þ': 'b',
    'þ': 'b',
    'ß': 'B',
    '×': 'x',
    '÷': '/',
  };
  final out = StringBuffer();
  for (final rune in texto.runes) {
    if (rune == 10 || rune == 13 || rune == 8) {
      out.writeCharCode(rune);
      continue;
    }
    final ch = String.fromCharCode(rune);
    final mapped = pares[ch];
    if (mapped != null) {
      out.write(mapped);
      continue;
    }
    if (rune >= 32 && rune <= 126) {
      out.writeCharCode(rune);
      continue;
    }
    out.write(' ');
  }
  return out.toString();
}

String preencherDireita(String texto, int largura, [String caractere = ' ']) {
  if (texto.length >= largura) return texto.substring(0, largura);
  return texto + caractere * (largura - texto.length);
}

String preencherEsquerda(String texto, int largura, [String caractere = ' ']) {
  if (texto.length >= largura) {
    return texto.substring(texto.length - largura);
  }
  return caractere * (largura - texto.length) + texto;
}

/// Centers [texto] in [largura] columns, padding with [caractere].
/// Extra padding, if the remaining width is odd, goes to the right.
String centralizar(String texto, int largura, [String caractere = ' ']) {
  if (texto.length >= largura) return texto.substring(0, largura);
  final esquerda = (largura - texto.length) ~/ 2;
  return preencherDireita(caractere * esquerda + texto, largura, caractere);
}

/// Converte os marcadores de quebra do ACBr no texto adicional da NFC-e
/// (`infCpl`, `infAdFisco`, `obsCont`) em quebras de linha reais.
///
/// O Pascal configura `QuebradeLinha` como `|` (padrão do ACBr). O rnxemit
/// (e o ACBr ao gravar o comprovante TEF) troca `\n` por `;`. Os dois
/// entram como quebra; o espaçamento do texto é preservado.
String quebrasLinhaInfAdic(String texto) {
  if (texto.isEmpty) return texto;
  return texto.replaceAll('|', '\n').replaceAll(';', '\n');
}

/// Word-wraps [texto] at [colunas]. Existing line breaks are kept.
/// A word longer than [colunas] is split mid-word. The break character
/// at the wrap point is consumed and does not appear at the start of
/// the next line.
List<String> quebrarTexto(String texto, int colunas) {
  if (colunas <= 0) return [texto];
  var s = texto.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final linhas = <String>[];
  var pos = 0;
  while (pos < s.length) {
    var fim = pos + colunas - 1;
    if (s.length > fim + 1) {
      if (s[fim + 1] == ' ' || s[fim + 1] == '\n') {
        fim++;
      } else {
        var p = fim;
        while (p > pos && s[p] != ' ' && s[p] != '\n') {
          p--;
        }
        if (p > pos) fim = p;
      }
    } else {
      fim = s.length - 1;
    }
    final lf = s.indexOf('\n', pos);
    if (lf >= 0 && lf < fim) {
      fim = lf;
    }
    if (fim >= s.length) fim = s.length - 1;
    if (fim < pos) fim = pos;
    linhas.add(s.substring(pos, fim + 1).replaceAll('\n', ''));
    pos = fim + 1;
    while (pos < s.length && (s[pos] == ' ' || s[pos] == '\n')) {
      if (s[pos] == '\n') linhas.add('');
      pos++;
    }
  }
  if (linhas.isEmpty) return [''];
  return linhas;
}

/// Justifies the parts of [texto] around each [separador], filling up
/// to [largura] columns. Leftover spaces go to the rightmost gaps.
String justificar(String texto, int largura, {String separador = '|'}) {
  var result = texto.length > largura ? texto.substring(0, largura) : texto;
  const substituto = '\u0001';
  var sep = separador;
  if (sep == ' ') {
    result = result.replaceAll(sep, substituto);
    sep = substituto;
  }
  var nSep = 0;
  var i = 0;
  while (true) {
    final p = result.indexOf(sep, i);
    if (p < 0) break;
    nSep++;
    i = p + sep.length;
  }
  if (nSep < 1) return preencherDireita(result, largura);
  result = result.trim();
  final comprimentoSemSep = result.length - nSep * sep.length;
  final espacos = largura - comprimentoSemSep;
  if (espacos < 0) {
    return result.replaceAll(sep, ' ').substring(0, largura);
  }
  final porVao = nSep == 0 ? 0 : espacos ~/ nSep;
  var resto = espacos - porVao * nSep;
  final partes = result.split(sep);
  final out = StringBuffer(partes.first);
  final vaos = partes.length - 1;
  for (var v = 0; v < vaos; v++) {
    // extras go to the last gaps: when remaining index from the end
    // nFeito starts at nSep and decreases; extra when nFeito <= resto
    final nFeito = nSep - v;
    final extra = nFeito <= resto ? 1 : 0;
    out.write(' ' * (porVao + extra));
    out.write(partes[v + 1]);
  }
  return out.toString();
}

/// Parses a decimal number (dot or comma) into integer cents, rounding
/// half up to two decimal places.
int centavosDe(String bruto) {
  var s = bruto.trim().replaceAll(' ', '');
  if (s.isEmpty) return 0;
  var neg = false;
  if (s.startsWith('-')) {
    neg = true;
    s = s.substring(1);
  } else if (s.startsWith('+')) {
    s = s.substring(1);
  }
  if (s.contains(',')) {
    s = s.replaceAll('.', '').replaceAll(',', '.');
  }
  final ponto = s.indexOf('.');
  var inteiro = ponto < 0 ? s : s.substring(0, ponto);
  var frac = ponto < 0 ? '' : s.substring(ponto + 1);
  inteiro = inteiro.replaceAll(RegExp(r'[^0-9]'), '');
  frac = frac.replaceAll(RegExp(r'[^0-9]'), '');
  if (inteiro.isEmpty) inteiro = '0';
  var arredonda = false;
  if (frac.length > 2) {
    arredonda = frac.codeUnitAt(2) >= 53; // '5'
    frac = frac.substring(0, 2);
  }
  frac = frac.padRight(2, '0');
  var n = int.parse(inteiro) * 100 + int.parse(frac);
  if (arredonda) n++;
  return neg ? -n : n;
}

/// Formats [centavos] as Brazilian money: `1.234,56`.
///
/// [sinal]: `''` prints a leading minus when negative; `'+'` always
/// prints `+` or `-`.
String formatarDinheiro(int centavos, {String sinal = ''}) {
  final neg = centavos < 0;
  final n = centavos.abs();
  final inteiro = n ~/ 100;
  final frac = (n % 100).toString().padLeft(2, '0');
  final digitos = inteiro.toString();
  final comMilhar = StringBuffer();
  for (var i = 0; i < digitos.length; i++) {
    final restantes = digitos.length - i;
    if (i > 0 && restantes % 3 == 0) comMilhar.write('.');
    comMilhar.write(digitos[i]);
  }
  final corpo = '$comMilhar,$frac';
  if (sinal == '+') {
    return (neg ? '-' : '+') + corpo;
  }
  return (neg ? '-' : '') + corpo;
}

String formatarQuantidade(String bruto) {
  var s = bruto.trim();
  if (s.isEmpty) return '0';
  if (s.contains(',')) {
    s = s.replaceAll('.', '').replaceAll(',', '.');
  }
  final ponto = s.indexOf('.');
  if (ponto < 0) return s.replaceAll(RegExp(r'[^0-9-]'), '');
  var inteiro = s.substring(0, ponto).replaceAll(RegExp(r'[^0-9-]'), '');
  var frac = s.substring(ponto + 1).replaceAll(RegExp(r'[^0-9]'), '');
  if (inteiro.isEmpty || inteiro == '-') inteiro = '${inteiro}0';
  if (frac.replaceAll('0', '').isEmpty) return inteiro;
  if (frac.length > 2) {
    final arredonda = frac.length > 2 && frac.codeUnitAt(2) >= 53;
    frac = frac.substring(0, 2);
    if (arredonda) {
      final n = int.parse(inteiro) * 100 + int.parse(frac.padRight(2, '0')) + 1;
      return formatarDinheiro(n);
    }
  }
  frac = frac.padRight(2, '0');
  return '${inteiro.replaceAll('.', '')},${frac}';
}

String soDigitos(String s) => s.replaceAll(RegExp(r'[^0-9]'), '');

String formatarCnpj(String cnpj) {
  final d = soDigitos(cnpj);
  if (d.length != 14) return cnpj;
  return '${d.substring(0, 2)}.${d.substring(2, 5)}.${d.substring(5, 8)}/'
      '${d.substring(8, 12)}-${d.substring(12)}';
}

String formatarCpf(String cpf) {
  final d = soDigitos(cpf);
  if (d.length != 11) return cpf;
  return '${d.substring(0, 3)}.${d.substring(3, 6)}.${d.substring(6, 9)}-'
      '${d.substring(9)}';
}

String formatarCep(String cep) {
  final d = soDigitos(cep);
  if (d.length != 8) return cep;
  return '${d.substring(0, 5)}-${d.substring(5)}';
}

String formatarFone(String fone) {
  final d = soDigitos(fone);
  if (d.length == 10) {
    return '(${d.substring(0, 2)}) ${d.substring(2, 6)}-${d.substring(6)}';
  }
  if (d.length == 11) {
    return '(${d.substring(0, 2)}) ${d.substring(2, 7)}-${d.substring(7)}';
  }
  return fone;
}

const _mascaraIe = <String, String>{
  'AC': '00.000.000/000-00',
  'AL': '000000000',
  'AM': '00.000.000-0',
  'AP': '000000000',
  'BA': '000000-00',
  'CE': '00000000-0',
  'DF': '00000000000-00',
  'ES': '00000000-0',
  'GO': '00.000.000-0',
  'MA': '000000000',
  'MG': '000.000.000/0000',
  'MS': '000000000',
  'MT': '0000000000-0',
  'PA': '00-000000-0',
  'PB': '00000000-0',
  'PE': '0000000-00',
  'PI': '000000000',
  'PR': '00000000-00',
  'RJ': '00.000.00-0',
  'RN': '00.000.000-0',
  'RO': '0000000000000-0',
  'RR': '00000000-0',
  'RS': '000/0000000',
  'SC': '000.000.000',
  'SE': '00000000-0',
  'SP': '000.000.000.000',
  'TO': '00000000000',
};

/// Formats a state inscription [ie] according to [uf]. If the number of
/// digits does not match the mask, the original value is returned.
String formatarIe(String ie, String uf) {
  final d = soDigitos(ie);
  if (d.isEmpty) return ie;
  final mask = _mascaraIe[uf.toUpperCase()];
  if (mask == null) return ie;
  final precisos = mask.split('').where((c) => c == '0').length;
  if (d.length != precisos) return ie;
  final out = StringBuffer();
  var i = 0;
  for (final c in mask.split('')) {
    if (c == '0') {
      out.write(d[i]);
      i++;
    } else {
      out.write(c);
    }
  }
  return out.toString();
}

/// Formats an ISO-8601 stamp using the clock as written, without shifting
/// the time zone: `27/11/2026 14:30:00`.
String? formatarDataHora(String? bruto) {
  if (bruto == null || bruto.trim().isEmpty) return null;
  final m = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})(?:[T ](\d{2}):(\d{2})(?::(\d{2}))?)?',
  ).firstMatch(bruto.trim());
  if (m == null) return bruto.trim();
  final data = '${m[3]}/${m[2]}/${m[1]}';
  if (m[4] == null) return data;
  final seg = m[6] ?? '00';
  return '$data ${m[4]}:${m[5]}:$seg';
}

String zeros(int valor, int casas) => valor.toString().padLeft(casas, '0');
