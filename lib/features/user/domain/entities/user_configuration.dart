class UserConfiguration {
  final UserConfigurationResult? result;

  const UserConfiguration({this.result});

  @override
  List<Object?> get props => [result];
}

class UserConfigurationResult {
  final int? code;
  final String? msg;
  final UserProfile? result;

  const UserConfigurationResult({this.code, this.msg, this.result});
}

class UserProfile {
  final String? name;
  final String? email;
  final int? id;
  final String? lastName;
  final String? rol;
  final String? muelleOption;
  final bool? accessProductionModule;
  final bool? allowMoveExcessProduction;
  final bool? hideValidatePicking;
  final bool? locationPickingManual;
  final bool? manualProductSelection;
  final bool? manualQuantity;
  final bool? manualSpringSelection;
  final List<AllowedWarehouse>? allowedWarehouses;
  final bool? showDetallesPicking;
  final bool? showNextLocationsInDetails;
  final bool? locationPackManual;
  final bool? showDetallesPack;
  final bool? showNextLocationsInDetailsPack;
  final bool? manualProductSelectionPack;
  final bool? manualQuantityPack;
  final bool? manualSpringSelectionPack;
  final bool? scanProduct;
  final bool? allowMoveExcess;
  final bool? hideExpectedQty;
  final bool? manualProductReading;
  final bool? manualSourceLocation;
  final bool? showOwnerField;
  final bool? manualProductSelectionTransfer;
  final bool? allowPriorExpirationDate;
  final bool? manualSourceLocationTransfer;
  final bool? manualDestLocationTransfer;
  final bool? manualQuantityTransfer;
  final bool? countQuantityInventory;

  final bool? hideValidateTransfer;
  final bool? hideValidateReception;
  final bool? hideValidatePacking;
  final bool? hideValidateExpedition;

  final bool? updateItemInventory;

  final bool? scanDestinationLocationReception;
  final bool? updateLocationInventory;
  final bool? showPhotoTemperature;

  final String? returnsLocationDestOption;
  final bool? locationManualInventory;
  final bool? manualProductSelectionInventory;
  // manage_expiration_date_without_lot
  final bool? manageExpirationDateWithoutLot;
  // show_button_validate_cluster_picking
  final bool? showButtonValidateClusterPicking;
  // allow_validate_multiple: habilita seleccionar varios paquetes/productos
  // sueltos en expedición y validarlos en una sola operación.
  final bool? allowValidateMultiple;
  // hide_validate_item_expedition: oculta la acción de validar un paquete o
  // producto suelto individual dentro de la expedición.
  final bool? hideValidateItemExpedition;
  // allow_validate_receipt_multi: permite validar la recepción multiusuario.
  final bool? allowValidateReceiptMulti;
  // maneja_{tipo,peso}_empaque_packing_batch (Odoo): al crear el paquete se pide tipo de
  // empaque / peso (general para todo el packing: batch, pedido, consolidado).
  final bool? manejaTipoEmpaquePacking;
  final bool? manejaPesoEmpaquePacking;
  // access_stock_info_*: muestra el ícono de ubicaciones (POST
  // /api/product/stock_info) en el scan de producto de cada módulo.
  final bool? accessStockInfoPicking;
  final bool? accessStockInfoPacking;
  final bool? accessStockInfoReception;
  final bool? accessStockInfoTransfer;
  final bool? accessStockInfoInventory;
  final bool? accessStockInfoProduction;
  final bool? accessStockInfoExpedition;

  const UserProfile({
    this.id,
    this.lastName,
    this.muelleOption,
    this.name,
    this.email,
    this.rol,
    this.accessProductionModule,
    this.allowMoveExcessProduction,
    this.hideValidatePicking,
    this.locationPickingManual,
    this.manualProductSelection,
    this.manualQuantity,
    this.manualSpringSelection,
    this.allowedWarehouses,
    this.showDetallesPicking,
    this.showNextLocationsInDetails,
    this.locationPackManual,
    this.showDetallesPack,
    this.showNextLocationsInDetailsPack,
    this.manualProductSelectionPack,
    this.allowPriorExpirationDate,
    this.manualQuantityPack,
    this.manualSpringSelectionPack,
    this.scanProduct,
    this.allowMoveExcess,
    this.hideExpectedQty,
    this.manualProductReading,
    this.manualSourceLocation,
    this.showOwnerField,
    this.manualProductSelectionTransfer,
    this.manualSourceLocationTransfer,
    this.manualDestLocationTransfer,
    this.manualQuantityTransfer,
    this.countQuantityInventory,
    this.hideValidateTransfer,
    this.hideValidateReception,
    this.hideValidatePacking,
    this.hideValidateExpedition,
    this.updateItemInventory,
    this.scanDestinationLocationReception,
    this.updateLocationInventory,
    this.showPhotoTemperature,
    this.returnsLocationDestOption,
    this.locationManualInventory,
    this.manualProductSelectionInventory,
    this.manageExpirationDateWithoutLot,
    this.showButtonValidateClusterPicking,
    this.allowValidateMultiple,
    this.hideValidateItemExpedition,
    this.allowValidateReceiptMulti,
    this.manejaTipoEmpaquePacking,
    this.manejaPesoEmpaquePacking,
    this.accessStockInfoPicking,
    this.accessStockInfoPacking,
    this.accessStockInfoReception,
    this.accessStockInfoTransfer,
    this.accessStockInfoInventory,
    this.accessStockInfoProduction,
    this.accessStockInfoExpedition,
  });

  @override
  List<Object?> get props => [
        name,
        email,
        rol,
        accessProductionModule,
        allowMoveExcessProduction,
        hideValidatePicking,
        locationPickingManual,
        manualProductSelection,
        manualQuantity,
        manualSpringSelection,
        allowedWarehouses,
        showDetallesPicking,
        showNextLocationsInDetails,
        locationPackManual,
        showDetallesPack,
        showNextLocationsInDetailsPack,
        manualProductSelectionPack,
        allowPriorExpirationDate,
        manualQuantityPack,
        manualSpringSelectionPack,
        scanProduct,
        allowMoveExcess,
        hideExpectedQty,
        manualProductReading,
        manualSourceLocation,
        showOwnerField,
        manualProductSelectionTransfer,
        manualSourceLocationTransfer,
        manualDestLocationTransfer,
        manualQuantityTransfer,
        countQuantityInventory,
        hideValidateTransfer,
        hideValidateReception,
        hideValidatePacking,
        hideValidateExpedition,
        updateItemInventory,
        scanDestinationLocationReception,
        updateLocationInventory,
        showPhotoTemperature,
        returnsLocationDestOption,
        locationManualInventory,
        manualProductSelectionInventory,
        manageExpirationDateWithoutLot,
        showButtonValidateClusterPicking,
        allowValidateMultiple,
        hideValidateItemExpedition,
        allowValidateReceiptMulti,
        manejaTipoEmpaquePacking,
        manejaPesoEmpaquePacking,
        accessStockInfoPicking,
        accessStockInfoPacking,
        accessStockInfoReception,
        accessStockInfoTransfer,
        accessStockInfoInventory,
        accessStockInfoProduction,
        accessStockInfoExpedition,
      ];
}

class AllowedWarehouse {
  final int? id;
  final String? name;
  const AllowedWarehouse({this.id, this.name});
}
