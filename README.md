# nfelib

Dart library for the Brazilian Nota Fiscal Eletrônica (NF-e / NFC-e).

## Chave de acesso

The DANFE has a 44-digit access key (Chave de Acesso) and a check digit (DV).
This library can:

- Calculate the check digit from a 43-digit key (`dvChaveNFe`)
- Validate a 44-digit key (`chaveNfeValida`)

```dart
if (!chaveNfeValida(codBarras)) {
  print('DANFE com DV inválido, leia novamente');
}
```

## DANFCe em ESC/POS

`montarDanfce` reads an authorized `nfeProc` or a signed `NFe` (offline
contingency, still without protocol) and builds a receipt for 80 mm
paper, 48 columns in Font A or 64 in condensed Font B. `EscPos` turns
that document into generic ESC/POS bytes. `previewDanfce` is the same
receipt as plain text.

`PerfilImpressora` describes the target printer: column widths, whether
the QR Code is sent with the native command (`GS ( k`) or as a raster
image (`GS v 0`), and whether the paper is fully cut, partially cut or
left uncut. `PerfilImpressora.padrao` matches a generic 80 mm ESC/POS
device (Elgin, Bematech, Daruma, Tanca, Control iD, Sweda, Epson and
others in ESC/POS mode). Override the fields for a specific device;
named presets are added only when the values have been confirmed on
that model.

The printed layout follows the official DANFE NFC-e receipt (header,
items, totals, payments, access key, consumer, protocol, QR Code,
Lei 12.741 taxes and footer). Accented characters are folded to ASCII,
as in a printer without a code page selected.

```dart
final nota = DanfceNfce.fromXml(xml);
final doc = montarDanfce(nota, const DanfceOpcoes(
  sistema: 'Fonte: IBPT  Aplicativo: Rednaxel 0.9.3',
  site: 'Loja: 0001 - Operador(a): 1 - Caixa',
  vTribFed: 120,
  vTribEst: 80,
));
final texto = previewDanfce(doc);
final bytes = const EscPos().emitir(doc);

// Printer without native QR:
final raster = const EscPos(PerfilImpressora(modoQr: ModoQr.raster))
    .emitir(doc);
```

This package is Dart-only (no Flutter).

## License

BSD 3-Clause. See LICENSE and AUTHORS.
