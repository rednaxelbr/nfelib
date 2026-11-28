// Copyright (c) 2026, Rednaxel Informática Ltda. Please see the AUTHORS
// file for details. All rights reserved. Use of this source code is governed
// by a BSD-style license that can be found in the LICENSE file.

import 'dart:typed_data';

import 'package:qr/qr.dart';

import 'documento.dart';
import 'perfil.dart';

const _esc = 0x1B;
const _gs = 0x1D;
const _lf = 0x0A;

/// Translates a [DocumentoDanfce] into generic ESC/POS bytes.
///
/// The command set (`ESC @`, `ESC !`, `ESC a`, `GS ( k` or `GS v 0`,
/// `GS V`) is the one used by most 80 mm thermal printers in ESC/POS
/// mode, regardless of brand. [perfil] selects columns, QR encoding
/// and cut style for a given device.
class EscPos {
  const EscPos([this.perfil = PerfilImpressora.padrao]);

  final PerfilImpressora perfil;

  Uint8List emitir(DocumentoDanfce doc) {
    final out = <int>[];
    var alinhamento = Alinhamento.esquerda;
    var estilo = 0;

    void aplicarAlinhamento(Alinhamento a) {
      if (a == alinhamento) return;
      alinhamento = a;
      final n = switch (a) {
        Alinhamento.esquerda => 0,
        Alinhamento.centro => 1,
        Alinhamento.direita => 2,
      };
      out.addAll([_esc, 0x61, n]);
    }

    void aplicarEstilo(int n) {
      if (n == estilo) return;
      estilo = n;
      out.addAll([_esc, 0x21, n]);
    }

    int bits({
      required bool condensado,
      required bool negrito,
      required bool larguraDupla,
      required bool alturaDupla,
    }) {
      var n = 0;
      if (condensado) n |= 0x01;
      if (negrito) n |= 0x08;
      if (alturaDupla) n |= 0x10;
      if (larguraDupla) n |= 0x20;
      return n;
    }

    for (final inst in doc.instrucoes) {
      switch (inst) {
        case InstrucaoReset():
          out.addAll([_esc, 0x40]);
          alinhamento = Alinhamento.esquerda;
          estilo = 0;
        case InstrucaoAvanco(:final linhas):
          for (var i = 0; i < linhas; i++) {
            out.add(_lf);
          }
        case InstrucaoCorte():
          switch (perfil.corte) {
            case TipoCorte.total:
              out.addAll([_gs, 0x56, 0x00]);
            case TipoCorte.parcial:
              out.addAll([_gs, 0x56, 0x01]);
            case TipoCorte.nenhum:
              break;
          }
        case InstrucaoQr(
            :final dados,
            :final modulo,
            :final correcao,
          ):
          aplicarAlinhamento(Alinhamento.centro);
          out.addAll(_qr(
            dados,
            modo: perfil.modoQr,
            modulo: modulo,
            correcao: correcao,
          ));
        case InstrucaoTexto(
            :final trechos,
            :final alinhamento,
            :final condensado,
            :final negrito,
            :final larguraDupla,
            :final alturaDupla,
          ):
          aplicarAlinhamento(alinhamento);
          final atual = bits(
            condensado: condensado,
            negrito: negrito,
            larguraDupla: larguraDupla,
            alturaDupla: alturaDupla,
          );
          aplicarEstilo(atual);
          for (final t in trechos) {
            final local = t.negrito;
            final desejado = bits(
              condensado: condensado,
              negrito: local ?? negrito,
              larguraDupla: larguraDupla,
              alturaDupla: alturaDupla,
            );
            aplicarEstilo(desejado);
            out.addAll(_ascii(t.texto));
          }
          out.add(_lf);
      }
    }
    return Uint8List.fromList(out);
  }

  static List<int> _qr(
    String dados, {
    required ModoQr modo,
    required int modulo,
    required int correcao,
  }) {
    return switch (modo) {
      ModoQr.nativo => _qrNativo(dados, modulo: modulo, correcao: correcao),
      ModoQr.raster => _qrRaster(dados, modulo: modulo, correcao: correcao),
    };
  }

  /// Native QR, `GS ( k`: model 2, module [modulo], error level
  /// [correcao] (0 = L, encoded as the character `'0'`).
  static List<int> _qrNativo(
    String dados, {
    required int modulo,
    required int correcao,
  }) {
    final payload = _ascii(dados);
    final out = <int>[];
    // Select model: pL=4 pH=0 cn='1' fn='A' n1='2' n2=0
    out.addAll([_gs, 0x28, 0x6B, 4, 0, 0x31, 0x41, 0x32, 0x00]);
    // Module size: pL=3 pH=0 cn='1' fn='C' n
    out.addAll([_gs, 0x28, 0x6B, 3, 0, 0x31, 0x43, modulo]);
    // Error level: pL=3 pH=0 cn='1' fn='E' n='0'+level
    out.addAll([_gs, 0x28, 0x6B, 3, 0, 0x31, 0x45, 0x30 + correcao]);
    // Store data: pL pH are length+3, little endian, cn='1' fn='P' m='0'
    final tamanho = payload.length + 3;
    out.addAll([
      _gs,
      0x28,
      0x6B,
      tamanho & 0xFF,
      (tamanho >> 8) & 0xFF,
      0x31,
      0x50,
      0x30,
      ...payload,
    ]);
    // Print: pL=3 pH=0 cn='1' fn='Q' m='0'
    out.addAll([_gs, 0x28, 0x6B, 3, 0, 0x31, 0x51, 0x30]);
    return out;
  }

  /// Raster QR as `GS v 0`, for printers without `GS ( k`.
  static List<int> _qrRaster(
    String dados, {
    required int modulo,
    required int correcao,
  }) {
    final nivel = switch (correcao.clamp(0, 3)) {
      0 => QrErrorCorrectLevel.L,
      1 => QrErrorCorrectLevel.M,
      2 => QrErrorCorrectLevel.Q,
      _ => QrErrorCorrectLevel.H,
    };
    final codigo = QrCode.fromData(data: dados, errorCorrectLevel: nivel);
    final imagem = QrImage(codigo);
    const margem = 4;
    final modulos = imagem.moduleCount;
    final escala = modulo.clamp(1, 16);
    final lado = (modulos + margem * 2) * escala;
    final bytesPorLinha = (lado + 7) ~/ 8;
    final pixels = List<int>.filled(bytesPorLinha * lado, 0);

    bool escuro(int px, int py) {
      final mx = px - margem * escala;
      final my = py - margem * escala;
      if (mx < 0 || my < 0) return false;
      final cx = mx ~/ escala;
      final cy = my ~/ escala;
      if (cx >= modulos || cy >= modulos) return false;
      return imagem.isDark(cy, cx);
    }

    for (var y = 0; y < lado; y++) {
      for (var x = 0; x < lado; x++) {
        if (!escuro(x, y)) continue;
        pixels[y * bytesPorLinha + (x >> 3)] |= 0x80 >> (x & 7);
      }
    }

    return [
      _gs,
      0x76,
      0x30,
      0x00, // m = normal
      bytesPorLinha & 0xFF,
      (bytesPorLinha >> 8) & 0xFF,
      lado & 0xFF,
      (lado >> 8) & 0xFF,
      ...pixels,
    ];
  }

  static List<int> _ascii(String s) {
    final out = <int>[];
    for (final u in s.codeUnits) {
      out.add(u <= 0x7E ? u : 0x20);
    }
    return out;
  }
}
