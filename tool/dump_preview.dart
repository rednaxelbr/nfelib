import 'dart:io';
import 'package:nfelib/nfelib.dart';

void main() {
  const opcoes = DanfceOpcoes(
    sistema: 'Fonte: IBPT 2026.1  Aplicativo: Rednaxel 0.9.3',
    site: 'Loja: 0001 - Operador(a): 1 - Caixa Exemplo',
    vTribFed: 112,
    vTribEst: 85,
    vTribMun: 0,
  );
  for (final caso in [
    'normal',
    'desconto',
    'homologacao',
    'contingencia',
    'cpf',
  ]) {
    final xml = File('test/fixtures/$caso.xml').readAsStringSync();
    final linhas = previewDanfce(montarDanfce(DanfceNfce.fromXml(xml), opcoes));
    File('test/goldens/$caso.txt').writeAsStringSync('${linhas.join('\n')}\n');
    stdout.writeln('===== $caso =====');
    for (final l in linhas) {
      stdout.writeln(l);
    }
    stdout.writeln('');
  }
}
