import 'package:equatable/equatable.dart';

/// Dato destacado del informe ("Líneas", "12 de 20").
class IndicadorInforme extends Equatable {
  final String etiqueta;
  final String valor;
  const IndicadorInforme(this.etiqueta, this.valor);

  @override
  List<Object?> get props => [etiqueta, valor];
}

/// Barra horizontal: [valor] sobre [maximo] (por ejemplo, separado sobre
/// pedido). [detalle] va a la derecha ("8/10", "faltan 2").
class BarraInforme extends Equatable {
  final String etiqueta;
  final double valor;
  final double maximo;
  final String? detalle;
  const BarraInforme(this.etiqueta, this.valor, this.maximo, {this.detalle});

  @override
  List<Object?> get props => [etiqueta, valor, maximo, detalle];
}

class SeccionInforme extends Equatable {
  final String titulo;
  final List<BarraInforme> barras;
  final List<String> lineas;
  const SeccionInforme(this.titulo, {this.barras = const [], this.lineas = const []});

  @override
  List<Object?> get props => [titulo, barras, lineas];
}

/// Informe de uno o varios documentos de operación, para mostrar en el
/// chat con una dona de avance y barras.
class InformeOperacion extends Equatable {
  final String titulo;
  final String subtitulo;

  /// Avance general 0–100; null si no se puede calcular.
  final double? avance;
  final List<IndicadorInforme> indicadores;
  final List<SeccionInforme> secciones;

  const InformeOperacion({
    required this.titulo,
    required this.subtitulo,
    this.avance,
    this.indicadores = const [],
    this.secciones = const [],
  });

  @override
  List<Object?> get props => [titulo, subtitulo, avance, indicadores, secciones];
}
