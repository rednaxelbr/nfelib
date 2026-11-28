// Copyright (c) 2026, Rednaxel Informática Ltda. Please see the AUTHORS
// file for details. All rights reserved. Use of this source code is governed
// by a BSD-style license that can be found in the LICENSE file.

/// Horizontal alignment of a text line.
enum Alinhamento { esquerda, centro, direita }

/// A styled run of already-folded ASCII text.
class Trecho {
  const Trecho(this.texto, {this.negrito});

  final String texto;

  /// When non-null, overrides the line-level bold flag for this run.
  final bool? negrito;

  int get largura => texto.length;
}

/// One printer instruction: a text line or a command (reset, QR, cut, feed).
sealed class InstrucaoImpressao {
  const InstrucaoImpressao();
}

class InstrucaoReset extends InstrucaoImpressao {
  const InstrucaoReset();
}

class InstrucaoAvanco extends InstrucaoImpressao {
  const InstrucaoAvanco(this.linhas);
  final int linhas;
}

class InstrucaoCorte extends InstrucaoImpressao {
  const InstrucaoCorte();
}

class InstrucaoQr extends InstrucaoImpressao {
  const InstrucaoQr(this.dados, {this.modulo = 4, this.correcao = 0});
  final String dados;

  /// Module size for `GS ( k` (typically 4).
  final int modulo;

  /// Error level: 0 = L, 1 = M, 2 = Q, 3 = H. Encoded as ASCII `'0'`+level.
  final int correcao;
}

class InstrucaoTexto extends InstrucaoImpressao {
  const InstrucaoTexto({
    required this.trechos,
    this.alinhamento = Alinhamento.esquerda,
    this.condensado = true,
    this.negrito = false,
    this.larguraDupla = false,
    this.alturaDupla = false,
  });

  factory InstrucaoTexto.simples(
    String texto, {
    Alinhamento alinhamento = Alinhamento.esquerda,
    bool condensado = true,
    bool negrito = false,
    bool larguraDupla = false,
    bool alturaDupla = false,
  }) {
    return InstrucaoTexto(
      trechos: [Trecho(texto)],
      alinhamento: alinhamento,
      condensado: condensado,
      negrito: negrito,
      larguraDupla: larguraDupla,
      alturaDupla: alturaDupla,
    );
  }

  final List<Trecho> trechos;
  final Alinhamento alinhamento;
  final bool condensado;
  final bool negrito;
  final bool larguraDupla;
  final bool alturaDupla;

  String get texto => trechos.map((t) => t.texto).join();
}

/// The printable DANFCe: a sequence of instructions that can be rendered
/// as a text preview, as a documented markup, or as ESC/POS bytes.
class DocumentoDanfce {
  const DocumentoDanfce(this.instrucoes);

  final List<InstrucaoImpressao> instrucoes;

  /// Plain-text preview, one line per printed line. The QR Code is
  /// represented as `[QR Code]`. Accent folding is already applied.
  /// Reset, paper feed and cut are omitted.
  List<String> preview() {
    final linhas = <String>[];
    for (final inst in instrucoes) {
      switch (inst) {
        case InstrucaoTexto(:final texto):
          linhas.add(texto);
        case InstrucaoQr():
          linhas.add('[QR Code]');
        case InstrucaoAvanco():
        case InstrucaoReset():
        case InstrucaoCorte():
          break;
      }
    }
    return linhas;
  }

  /// Documented line-oriented markup, useful as a golden file.
  ///
  /// Each line is one instruction:
  ///
  /// - `{reset}`, `{corte}`, `{avanco:N}`
  /// - `{qr:M:E}payload` — module M, error level E, then the payload
  /// - `L c | text` — alignment (`L`/`C`/`R`) and flags, then the text
  ///
  /// Flags: `c` condensed (Font B), `b` bold, `e` double width, `h`
  /// double height. Inline bold runs are wrapped in `**...**`.
  List<String> marcacao() {
    final linhas = <String>[];
    for (final inst in instrucoes) {
      switch (inst) {
        case InstrucaoReset():
          linhas.add('{reset}');
        case InstrucaoCorte():
          linhas.add('{corte}');
        case InstrucaoAvanco(linhas: final n):
          linhas.add('{avanco:$n}');
        case InstrucaoQr(:final dados, :final modulo, :final correcao):
          linhas.add('{qr:$modulo:$correcao}$dados');
        case InstrucaoTexto():
          linhas.add(_marcacaoTexto(inst));
      }
    }
    return linhas;
  }
}

/// Reads the markup produced by [DocumentoDanfce.marcacao].
DocumentoDanfce documentoDaMarcacao(List<String> linhas) {
  final inst = <InstrucaoImpressao>[];
  for (final raw in linhas) {
    final linha = raw;
    if (linha.trim().isEmpty) continue;
    if (linha == '{reset}') {
      inst.add(const InstrucaoReset());
      continue;
    }
    if (linha == '{corte}') {
      inst.add(const InstrucaoCorte());
      continue;
    }
    final avanco = RegExp(r'^\{avanco:(\d+)\}$').firstMatch(linha);
    if (avanco != null) {
      inst.add(InstrucaoAvanco(int.parse(avanco[1]!)));
      continue;
    }
    final qr = RegExp(r'^\{qr:(\d+):(\d+)\}(.*)$').firstMatch(linha);
    if (qr != null) {
      inst.add(InstrucaoQr(
        qr[3]!,
        modulo: int.parse(qr[1]!),
        correcao: int.parse(qr[2]!),
      ));
      continue;
    }
    inst.add(_textoDaMarcacao(linha));
  }
  return DocumentoDanfce(inst);
}

String _marcacaoTexto(InstrucaoTexto t) {
  final ali = switch (t.alinhamento) {
    Alinhamento.esquerda => 'L',
    Alinhamento.centro => 'C',
    Alinhamento.direita => 'R',
  };
  final flags = StringBuffer();
  if (t.condensado) flags.write('c');
  if (t.negrito) flags.write('b');
  if (t.larguraDupla) flags.write('e');
  if (t.alturaDupla) flags.write('h');
  final corpo = StringBuffer();
  for (final trecho in t.trechos) {
    final local = trecho.negrito;
    final marca = local != null && local != t.negrito;
    if (marca && local == true) corpo.write('**');
    corpo.write(trecho.texto.replaceAll('**', ''));
    if (marca && local == true) corpo.write('**');
  }
  return '$ali $flags | $corpo';
}

InstrucaoTexto _textoDaMarcacao(String linha) {
  final sep = linha.indexOf('|');
  if (sep < 0) {
    return InstrucaoTexto.simples(linha);
  }
  final meta = linha.substring(0, sep).trim();
  final corpo = sep + 1 < linha.length && linha[sep + 1] == ' '
      ? linha.substring(sep + 2)
      : linha.substring(sep + 1);
  var alinhamento = Alinhamento.esquerda;
  var condensado = false;
  var negrito = false;
  var larguraDupla = false;
  var alturaDupla = false;
  if (meta.isNotEmpty) {
    switch (meta[0]) {
      case 'C':
        alinhamento = Alinhamento.centro;
      case 'R':
        alinhamento = Alinhamento.direita;
      default:
        alinhamento = Alinhamento.esquerda;
    }
    for (final c in meta.substring(1).trim().split('')) {
      switch (c) {
        case 'c':
          condensado = true;
        case 'b':
          negrito = true;
        case 'e':
          larguraDupla = true;
        case 'h':
          alturaDupla = true;
      }
    }
  }
  final trechos = <Trecho>[];
  final re = RegExp(r'\*\*(.+?)\*\*');
  var pos = 0;
  for (final m in re.allMatches(corpo)) {
    if (m.start > pos) {
      trechos.add(Trecho(corpo.substring(pos, m.start)));
    }
    trechos.add(Trecho(m[1]!, negrito: true));
    pos = m.end;
  }
  if (pos < corpo.length) trechos.add(Trecho(corpo.substring(pos)));
  if (trechos.isEmpty) trechos.add(const Trecho(''));
  return InstrucaoTexto(
    trechos: trechos,
    alinhamento: alinhamento,
    condensado: condensado,
    negrito: negrito,
    larguraDupla: larguraDupla,
    alturaDupla: alturaDupla,
  );
}

/// Plain-text preview of [doc].
List<String> previewDanfce(DocumentoDanfce doc) => doc.preview();
