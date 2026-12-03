## 0.2.1 2026-12-03

- No DANFCe, `;` e `|` no `infCpl` (e no demais texto adicional) passam a quebrar a linha, como o ACBr, preservando o espaçamento do comprovante TEF.
- O DANFCe não imprime `<obsCont>` por padrão (observações internas como RNXABERTURA). A opção `imprimirObsCont` liga essa impressão se precisar.

## 0.2.0 2026-11-27

- SDK mínimo passou a ser Dart 3
- Impressão do DANFCe em ESC/POS genérico (80 mm, 64 colunas condensadas)
- `EscPos` e `PerfilImpressora`: colunas, QR nativo (`GS ( k`) ou raster (`GS v 0`), corte total, parcial ou nenhum
- LICENSE: cláusula BSD-3 com o nome da Rednaxel; incluído AUTHORS

## 0.1.1 2021-04-30

- Minor tweaks for better score

## 0.1.0 2021-04-30

- First reviewed release
