// Copyright (c) 2026, Rednaxel Informática Ltda. Please see the AUTHORS
// file for details. All rights reserved. Use of this source code is governed
// by a BSD-style license that can be found in the LICENSE file.

import 'dart:io';
import 'dart:typed_data';

import 'package:nfelib/nfelib.dart';
import 'package:test/test.dart';

bool contem(List<int> hay, List<int> needle) {
  if (needle.isEmpty) return true;
  for (var i = 0; i <= hay.length - needle.length; i++) {
    var ok = true;
    for (var j = 0; j < needle.length; j++) {
      if (hay[i + j] != needle[j]) {
        ok = false;
        break;
      }
    }
    if (ok) return true;
  }
  return false;
}

DocumentoDanfce _docNormal() {
  final xml = File('test/fixtures/normal.xml').readAsStringSync();
  return montarDanfce(
    DanfceNfce.fromXml(xml),
    const DanfceOpcoes(
      sistema: 'Fonte: IBPT 2026.1  Aplicativo: Rednaxel 0.9.3',
      site: 'Loja: 0001 - Operador(a): 1 - Caixa Exemplo',
      vTribFed: 112,
      vTribEst: 85,
    ),
  );
}

void main() {
  late DocumentoDanfce doc;
  late Uint8List bytes;
  late String payload;

  setUpAll(() {
    doc = _docNormal();
    payload = DanfceNfce.fromXml(
      File('test/fixtures/normal.xml').readAsStringSync(),
    ).qrCode!;
    bytes = const EscPos().emitir(doc);
  });

  test('perfil padrão é 80 mm, QR nativo e corte total', () {
    const p = PerfilImpressora.padrao;
    expect(p.colunasNormal, 48);
    expect(p.colunasCondensada, 64);
    expect(p.condensado, isTrue);
    expect(p.modoQr, ModoQr.nativo);
    expect(p.qrModulo, 4);
    expect(p.corte, TipoCorte.total);
    expect(p.linhasEntreCupons, 4);
  });

  test('começa com ESC @ (reset)', () {
    expect(bytes[0], 0x1B);
    expect(bytes[1], 0x40);
  });

  test('usa ESC ! com o bit de condensado', () {
    var achou = false;
    for (var i = 0; i < bytes.length - 2; i++) {
      if (bytes[i] == 0x1B &&
          bytes[i + 1] == 0x21 &&
          (bytes[i + 2] & 0x01) != 0) {
        achou = true;
        break;
      }
    }
    expect(achou, isTrue);
  });

  test('usa ESC a para centralizar', () {
    expect(contem(bytes, [0x1B, 0x61, 0x01]), isTrue);
  });

  test('emite QR nativo GS ( k, modelo 2, módulo 4, nível L', () {
    expect(contem(bytes, [0x1D, 0x28, 0x6B, 4, 0, 0x31, 0x41, 0x32, 0x00]),
        isTrue);
    expect(contem(bytes, [0x1D, 0x28, 0x6B, 3, 0, 0x31, 0x43, 4]), isTrue);
    expect(contem(bytes, [0x1D, 0x28, 0x6B, 3, 0, 0x31, 0x45, 0x30]), isTrue);
    expect(contem(bytes, [0x1D, 0x28, 0x6B, 3, 0, 0x31, 0x51, 0x30]), isTrue);
    expect(contem(bytes, payload.codeUnits), isTrue);
  });

  test('termina com avanço e corte total GS V 0', () {
    expect(contem(bytes, [0x1D, 0x56, 0x00]), isTrue);
    final corte = bytes.length - 3;
    expect(bytes.sublist(corte), [0x1D, 0x56, 0x00]);
    expect(bytes.sublist(corte - 4, corte), [0x0A, 0x0A, 0x0A, 0x0A]);
  });

  test('corte parcial emite GS V 1', () {
    final out =
        const EscPos(PerfilImpressora(corte: TipoCorte.parcial)).emitir(doc);
    expect(contem(out, [0x1D, 0x56, 0x01]), isTrue);
    expect(contem(out, [0x1D, 0x56, 0x00]), isFalse);
  });

  test('sem corte não emite GS V', () {
    final out =
        const EscPos(PerfilImpressora(corte: TipoCorte.nenhum)).emitir(doc);
    expect(contem(out, [0x1D, 0x56, 0x00]), isFalse);
    expect(contem(out, [0x1D, 0x56, 0x01]), isFalse);
    expect(out.sublist(out.length - 4), [0x0A, 0x0A, 0x0A, 0x0A]);
  });

  test('QR raster usa GS v 0 e não o comando nativo', () {
    final out =
        const EscPos(PerfilImpressora(modoQr: ModoQr.raster)).emitir(doc);
    expect(contem(out, [0x1D, 0x76, 0x30, 0x00]), isTrue);
    expect(contem(out, [0x1D, 0x28, 0x6B]), isFalse);
    final i = _indice(out, [0x1D, 0x76, 0x30, 0x00]);
    expect(i, greaterThanOrEqualTo(0));
    final bytesPorLinha = out[i + 4] + (out[i + 5] << 8);
    final altura = out[i + 6] + (out[i + 7] << 8);
    expect(bytesPorLinha, greaterThan(0));
    expect(altura, greaterThan(0));
    final dados = out.sublist(i + 8, i + 8 + bytesPorLinha * altura);
    expect(dados.any((b) => b != 0), isTrue);
  });

  test('contém o texto do emitente já sem acentos', () {
    expect(contem(bytes, 'EMPRESA EXEMPLO LTDA'.codeUnits), isTrue);
    expect(contem(bytes, 'CNPJ: 12.345.678/0001-95'.codeUnits), isTrue);
  });

  test('marcação redonda gera os mesmos bytes', () {
    final deNovo = documentoDaMarcacao(doc.marcacao());
    expect(const EscPos().emitir(deNovo), const EscPos().emitir(doc));
  });
}

int _indice(List<int> hay, List<int> needle) {
  for (var i = 0; i <= hay.length - needle.length; i++) {
    var ok = true;
    for (var j = 0; j < needle.length; j++) {
      if (hay[i + j] != needle[j]) {
        ok = false;
        break;
      }
    }
    if (ok) return i;
  }
  return -1;
}
