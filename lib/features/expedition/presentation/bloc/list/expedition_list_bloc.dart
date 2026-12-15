import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:wms_app/core/error/failures.dart';
import 'package:wms_app/core/usecases/usecase.dart';
import 'package:wms_app/features/expedition/domain/entities/expedicion_pedido.dart';
import 'package:wms_app/features/expedition/domain/usecases/fetch_expediciones_usecase.dart';
import 'package:wms_app/features/expedition/domain/usecases/get_expediciones_from_db_usecase.dart';

part 'expedition_list_event.dart';
part 'expedition_list_state.dart';

/// Bloc de lista de expediciones (solo lectura/búsqueda/orden). No maneja
/// certificación de productos ni acciones de detalle — eso es
/// responsabilidad de blocs separados que se agregarán cuando se construya
/// esa parte del módulo.
@injectable
class ExpedicionListBloc
    extends Bloc<ExpedicionListEvent, ExpedicionListState> {
  final FetchExpedicionesUseCase fetchExpedicionesUseCase;
  final GetExpedicionesFromDbUseCase getExpedicionesFromDbUseCase;

  List<ExpedicionPedido> _todasLasExpediciones = [];
  List<ExpedicionPedido> _expedicionesFiltradas = [];
  String currentFilterKey = '';
  String _secuencia = '';
  String _placa = '';
  String _currentSearchQuery = '';

  bool? ordenSecuencia = true;
  bool? ordenFecha;
  bool? ordenNombre;
  bool? ordenCliente;

  bool get tieneFiltroActivo =>
      ordenSecuencia != null ||
      ordenFecha != null ||
      ordenNombre != null ||
      ordenCliente != null;

  void _applySorting() {
    final comparadores = <int Function(ExpedicionPedido, ExpedicionPedido)>[];

    if (ordenSecuencia != null) {
      comparadores.add((a, b) {
        final sA = a.secuenciaWms?.trim() ?? '';
        final sB = b.secuenciaWms?.trim() ?? '';
        if (sA.isEmpty || sB.isEmpty) {
          return sA.isEmpty ? (sB.isEmpty ? 0 : 1) : -1;
        }
        final nA = num.tryParse(sA);
        final nB = num.tryParse(sB);
        final r =
            (nA != null && nB != null) ? nA.compareTo(nB) : sA.compareTo(sB);
        return ordenSecuencia! ? r : -r;
      });
    }

    if (ordenFecha != null) {
      comparadores.add((a, b) {
        final fA = a.fecha ?? DateTime(1900);
        final fB = b.fecha ?? DateTime(1900);
        final r = fA.compareTo(fB);
        return ordenFecha! ? r : -r;
      });
    }

    if (ordenNombre != null) {
      comparadores.add((a, b) {
        final nA = a.nombre ?? '';
        final nB = b.nombre ?? '';
        final r = nA.toLowerCase().compareTo(nB.toLowerCase());
        return ordenNombre! ? r : -r;
      });
    }

    if (ordenCliente != null) {
      comparadores.add((a, b) {
        final cA = a.cliente ?? '';
        final cB = b.cliente ?? '';
        final r = cA.toLowerCase().compareTo(cB.toLowerCase());
        return ordenCliente! ? r : -r;
      });
    }

    if (comparadores.isNotEmpty) {
      _expedicionesFiltradas.sort((a, b) {
        for (final cmp in comparadores) {
          final res = cmp(a, b);
          if (res != 0) return res;
        }
        return 0;
      });
    }
  }

  void _filterAndSort() {
    if (_currentSearchQuery.isEmpty) {
      _expedicionesFiltradas = List.from(_todasLasExpediciones);
    } else {
      final normalizedQuery = _normalizeText(_currentSearchQuery);
      _expedicionesFiltradas = _todasLasExpediciones.where((expedicion) {
        final nombre = _normalizeText(expedicion.nombre ?? '');
        final cliente = _normalizeText(expedicion.cliente ?? '');
        final documentoOrigen = _normalizeText(
          expedicion.documentoOrigen ?? '',
        );
        final placa = _normalizeText(expedicion.placaWms ?? '');
        final consolidado = _normalizeText(expedicion.consolidadoWms ?? '');
        return nombre.contains(normalizedQuery) ||
            cliente.contains(normalizedQuery) ||
            documentoOrigen.contains(normalizedQuery) ||
            placa.contains(normalizedQuery) ||
            consolidado.contains(normalizedQuery);
      }).toList();
    }
    _applySorting();
  }

  /// Lista completa sin filtrar por búsqueda — usada por el escaneo de
  /// ListExpeditionScreen para matchear aunque haya un texto de búsqueda
  /// activo que no incluya el resultado.
  List<ExpedicionPedido> get todasLasExpediciones => _todasLasExpediciones;

  ExpedicionListBloc({
    required this.fetchExpedicionesUseCase,
    required this.getExpedicionesFromDbUseCase,
  }) : super(const ExpedicionListInitial()) {
    on<FetchExpedicionesEvent>(_onFetchExpediciones);
    on<FetchExpedicionesFromDbEvent>(_onFetchExpedicionesFromDb);
    on<SearchExpedicionEvent>(_onSearchExpedicion);
    on<SortExpedicionListEvent>(_onSortExpedicionList);
    on<ResetSortAndFiltersExpedicionListEvent>(_onResetSortAndFilters);
  }

  Future<void> _onFetchExpediciones(
    FetchExpedicionesEvent event,
    Emitter<ExpedicionListState> emit,
  ) async {
    emit(const ExpedicionListLoading());

    final result = await fetchExpedicionesUseCase(
      FetchExpedicionesParams(isLoadinDialog: event.isLoadinDialog),
    );

    result.fold(
      (failure) => emit(ExpedicionListError(_mapFailureMessage(failure))),
      (fetchResult) {
        _todasLasExpediciones = fetchResult.expediciones;
        _secuencia = fetchResult.secuencia;
        _placa = fetchResult.placa;
        _filterAndSort();
        if (fetchResult.needsUpdate) {
          emit(const NeedUpdateVersionExpedicionState());
        }
        emit(ExpedicionesLoaded(
          _expedicionesFiltradas,
          secuencia: _secuencia,
          placa: _placa,
        ));
      },
    );
  }

  Future<void> _onFetchExpedicionesFromDb(
    FetchExpedicionesFromDbEvent event,
    Emitter<ExpedicionListState> emit,
  ) async {
    emit(const ExpedicionListDbLoading());

    final result = await getExpedicionesFromDbUseCase(NoParams());

    result.fold(
      (failure) => emit(ExpedicionListError(_mapFailureMessage(failure))),
      (expediciones) {
        _todasLasExpediciones = expediciones;
        _filterAndSort();
        emit(ExpedicionesLoaded(
          _expedicionesFiltradas,
          secuencia: _secuencia,
          placa: _placa,
        ));
      },
    );
  }

  void _onSearchExpedicion(
    SearchExpedicionEvent event,
    Emitter<ExpedicionListState> emit,
  ) {
    _currentSearchQuery = event.query.trim();
    _filterAndSort();
    emit(ExpedicionesLoaded(
      _expedicionesFiltradas,
      secuencia: _secuencia,
      placa: _placa,
    ));
  }

  void _onSortExpedicionList(
    SortExpedicionListEvent event,
    Emitter<ExpedicionListState> emit,
  ) {
    switch (event.field) {
      case 'secuencia':
        ordenSecuencia =
            ordenSecuencia == event.ascending ? null : event.ascending;
        break;
      case 'fecha':
        ordenFecha =
            ordenFecha == event.ascending ? null : event.ascending;
        break;
      case 'nombre':
        ordenNombre =
            ordenNombre == event.ascending ? null : event.ascending;
        break;
      case 'cliente':
        ordenCliente =
            ordenCliente == event.ascending ? null : event.ascending;
        break;
    }

    _filterAndSort();
    emit(ExpedicionesLoaded(
      _expedicionesFiltradas,
      secuencia: _secuencia,
      placa: _placa,
    ));
  }

  void _onResetSortAndFilters(
    ResetSortAndFiltersExpedicionListEvent event,
    Emitter<ExpedicionListState> emit,
  ) {
    ordenSecuencia = null;
    ordenFecha = null;
    ordenNombre = null;
    ordenCliente = null;

    _filterAndSort();
    emit(ExpedicionesLoaded(
      _expedicionesFiltradas,
      secuencia: _secuencia,
      placa: _placa,
    ));
  }

  String _mapFailureMessage(Failure failure) {
    return switch (failure) {
      NetworkFailure() => 'Sin conexión a Internet',
      ServerFailure() => failure.message,
      CacheFailure() => 'Error al leer datos locales',
      _ => 'Error inesperado',
    };
  }

  static String _normalizeText(String input) {
    const Map<String, String> accentMap = {
      'á': 'a',
      'é': 'e',
      'í': 'i',
      'ó': 'o',
      'ú': 'u',
      'ü': 'u',
      'ñ': 'n',
    };
    return input
        .trim()
        .toLowerCase()
        .split('')
        .map((char) => accentMap[char] ?? char)
        .join();
  }
}
