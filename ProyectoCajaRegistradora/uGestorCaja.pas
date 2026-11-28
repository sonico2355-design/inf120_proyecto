unit uGestorCaja;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, uModelos;

type
  { ==========================================================================
    CLASE TGestorCaja
    Administra el catalogo de productos, la venta en preparacion, el historial
    de ventas, los cierres de jornada y la persistencia en archivos TextFile.
    ========================================================================== }
  TGestorCaja = class
  private
    FProductos: array[1..MAX_PRODUCTOS] of TProducto;
    FTotalProductos: Integer;
    FUltimoNumeroProducto: Integer;

    FVentas: array[1..MAX_VENTAS] of TVenta;
    FTotalVentas: Integer;
    FUltimoNumeroVenta: Integer;

    FCierres: array[1..MAX_CIERRES] of TCierreCaja;
    FTotalCierres: Integer;
    FUltimoNumeroCierre: Integer;

    FJornadaActual: Integer;
    FVentaEnPreparacion: TVenta;

    FArchivoProductos: String;
    FArchivoVentas: String;
    FArchivoCierres: String;

    function ObtenerFechaHoraActual: String;
    procedure GuardarProductos;
    procedure CargarProductos;
    procedure GuardarVentas;
    procedure CargarVentas;
    procedure GuardarCierres;
    procedure CargarCierres;
  public
    constructor Create(carpetaDatos: String);
    destructor Destroy; override;

    procedure CargarTodo;
    procedure GuardarTodo;

    { 1. Administracion de productos (sin stock ni inventario) }
    function AgregarProducto(nombre: String; precioTxt: String; var mensajeError: String): Boolean;
    function ModificarPrecioProducto(indice: Integer; nuevoPrecioTxt: String; var mensajeError: String): Boolean;
    function EliminarProducto(indice: Integer; var mensajeError: String): Boolean;
    function ObtenerTotalProductos: Integer;
    function ObtenerProducto(indice: Integer): TProducto;

    { 2. Venta en preparacion }
    function ObtenerVentaEnPreparacion: TVenta;
    function AgregarProductoAVentaActual(indiceProducto: Integer; unidadesTxt: String; var mensajeError: String): Boolean;
    function QuitarItemDeVentaActual(indiceItem: Integer; var mensajeError: String): Boolean;
    function PromediarProductoVentaActual(indiceItem: Integer; var mensajeError: String): Boolean;
    procedure VaciarVentaActual;

    { 3. Confirmacion de venta y metodos de pago }
    function ConfirmarVentaActual(esEfectivo: Boolean; montoRecibidoTxt: String;
      var cambioCalculado: Double; var codigoGenerado: String; var mensajeError: String): Boolean;

    { 4 y 5. Historial de ventas y anulacion }
    function ObtenerTotalVentas: Integer;
    function ObtenerVenta(indice: Integer): TVenta;
    function AnularVentaHistorial(indice: Integer; var mensajeError: String): Boolean;
    procedure GenerarDetalleVenta(indice: Integer; lineas: TStrings);

    { 6. Cierre de ventas del dia }
    function ObtenerJornadaActual: Integer;
    function ContarOperacionesJornadaActual: Integer;
    procedure GenerarResumenJornadaActual(lineas: TStrings);
    function CerrarJornadaActual(var codigoCierre: String; var mensajeError: String): Boolean;
    function ObtenerTotalCierres: Integer;
    function ObtenerCierre(indice: Integer): TCierreCaja;
    procedure GenerarDetalleCierreGuardado(indice: Integer; lineas: TStrings);
  end;

implementation

constructor TGestorCaja.Create(carpetaDatos: String);
var
  ruta: String;
begin
  ruta := IncludeTrailingPathDelimiter(carpetaDatos);
  FArchivoProductos := ruta + 'productos.txt';
  FArchivoVentas := ruta + 'ventas.txt';
  FArchivoCierres := ruta + 'cierres.txt';

  FTotalProductos := 0;
  FUltimoNumeroProducto := 0;
  FTotalVentas := 0;
  FUltimoNumeroVenta := 0;
  FTotalCierres := 0;
  FUltimoNumeroCierre := 0;
  FJornadaActual := 1;

  FVentaEnPreparacion := TVenta.Create('EN_PREPARACION', FJornadaActual);
  CargarTodo;
end;

destructor TGestorCaja.Destroy;
var
  i: Integer;
begin
  FVentaEnPreparacion.Free;

  for i := 1 to FTotalProductos do
    FProductos[i].Free;

  for i := 1 to FTotalVentas do
    FVentas[i].Free;

  for i := 1 to FTotalCierres do
    FCierres[i].Free;

  inherited Destroy;
end;

function TGestorCaja.ObtenerFechaHoraActual: String;
begin
  ObtenerFechaHoraActual := FormatDateTime('dd/mm/yyyy hh:nn:ss', Now);
end;

procedure TGestorCaja.CargarTodo;
begin
  CargarProductos;
  CargarVentas;
  CargarCierres;

  { Actualizar la jornada de la venta en preparacion luego de cargar }
  FVentaEnPreparacion.Free;
  FVentaEnPreparacion := TVenta.Create('EN_PREPARACION', FJornadaActual);
end;

procedure TGestorCaja.GuardarTodo;
begin
  GuardarProductos;
  GuardarVentas;
  GuardarCierres;
end;

{ ============================================================================
  Persistencia con archivos de texto estandar (TextFile)
  ============================================================================ }

procedure TGestorCaja.GuardarProductos;
var
  f: TextFile;
  i: Integer;
begin
  AssignFile(f, FArchivoProductos);
  Rewrite(f);
  WriteLn(f, FTotalProductos);
  WriteLn(f, FUltimoNumeroProducto);
  for i := 1 to FTotalProductos do
  begin
    WriteLn(f, FProductos[i].ObtenerCodigo);
    WriteLn(f, FProductos[i].ObtenerNombre);
    WriteLn(f, RealATexto(FProductos[i].ObtenerPrecio));
  end;
  CloseFile(f);
end;

procedure TGestorCaja.CargarProductos;
var
  f: TextFile;
  linea, cod, nom, precioTxt: String;
  cantidad, ultimoNum, i: Integer;
  precio: Double;
begin
  if not FileExists(FArchivoProductos) then
    Exit;

  AssignFile(f, FArchivoProductos);
  Reset(f);

  if Eof(f) then
  begin
    CloseFile(f);
    Exit;
  end;

  ReadLn(f, linea);
  if not TextoAEntero(linea, cantidad) then
  begin
    CloseFile(f);
    Exit;
  end;

  if not Eof(f) then
  begin
    ReadLn(f, linea);
    if not TextoAEntero(linea, ultimoNum) then
      ultimoNum := cantidad;
  end
  else
    ultimoNum := cantidad;

  FUltimoNumeroProducto := ultimoNum;

  for i := 1 to cantidad do
  begin
    if Eof(f) or (FTotalProductos >= MAX_PRODUCTOS) then
      Break;
    ReadLn(f, cod);
    if Eof(f) then Break;
    ReadLn(f, nom);
    if Eof(f) then Break;
    ReadLn(f, precioTxt);

    if TextoAReal(precioTxt, precio) and (precio > 0) and (LimpiarTexto(nom) <> '') then
    begin
      FTotalProductos := FTotalProductos + 1;
      FProductos[FTotalProductos] := TProducto.Create(cod, nom, precio);
    end;
  end;

  CloseFile(f);
end;

procedure TGestorCaja.GuardarVentas;
var
  f: TextFile;
  i, j: Integer;
  v: TVenta;
  item: TItemVenta;
begin
  AssignFile(f, FArchivoVentas);
  Rewrite(f);
  WriteLn(f, FTotalVentas);
  WriteLn(f, FUltimoNumeroVenta);
  WriteLn(f, FJornadaActual);

  for i := 1 to FTotalVentas do
  begin
    v := FVentas[i];
    WriteLn(f, v.ObtenerCodigo);
    WriteLn(f, v.ObtenerFechaHora);
    WriteLn(f, v.ObtenerMetodoPago);
    WriteLn(f, RealATexto(v.ObtenerTotal));
    WriteLn(f, RealATexto(v.ObtenerMontoRecibido));
    WriteLn(f, RealATexto(v.ObtenerCambio));
    WriteLn(f, v.ObtenerEstado);
    WriteLn(f, v.ObtenerNumeroJornada);
    if v.EstaCerrada then
      WriteLn(f, 'SI')
    else
      WriteLn(f, 'NO');
    WriteLn(f, v.ObtenerCantidadItems);

    for j := 1 to v.ObtenerCantidadItems do
    begin
      item := v.ObtenerItem(j);
      WriteLn(f, item.ObtenerCodigoProducto);
      WriteLn(f, item.ObtenerNombreProducto);
      WriteLn(f, RealATexto(item.ObtenerPrecioUnitario));
      WriteLn(f, item.ObtenerUnidadesCobro);
    end;
  end;

  CloseFile(f);
end;

procedure TGestorCaja.CargarVentas;
var
  f: TextFile;
  linea, cod, fecha, metodo, totTxt, recTxt, camTxt, estado, cerradaTxt: String;
  codProd, nomProd, precProdTxt, unidProdTxt: String;
  cantVentas, ultimoNum, jornadaAct, jornadaVenta, cantItems, unidades, i, j: Integer;
  tot, rec, cam, precProd: Double;
  nuevaVenta: TVenta;
begin
  if not FileExists(FArchivoVentas) then
    Exit;

  AssignFile(f, FArchivoVentas);
  Reset(f);

  if Eof(f) then
  begin
    CloseFile(f);
    Exit;
  end;

  ReadLn(f, linea);
  if not TextoAEntero(linea, cantVentas) then
  begin
    CloseFile(f);
    Exit;
  end;

  if not Eof(f) then
  begin
    ReadLn(f, linea);
    if not TextoAEntero(linea, ultimoNum) then
      ultimoNum := cantVentas;
  end
  else
    ultimoNum := cantVentas;

  if not Eof(f) then
  begin
    ReadLn(f, linea);
    if (not TextoAEntero(linea, jornadaAct)) or (jornadaAct < 1) then
      jornadaAct := 1;
  end
  else
    jornadaAct := 1;

  FUltimoNumeroVenta := ultimoNum;
  FJornadaActual := jornadaAct;

  for i := 1 to cantVentas do
  begin
    if Eof(f) or (FTotalVentas >= MAX_VENTAS) then
      Break;

    ReadLn(f, cod);
    if Eof(f) then Break;
    ReadLn(f, fecha);
    if Eof(f) then Break;
    ReadLn(f, metodo);
    if Eof(f) then Break;
    ReadLn(f, totTxt);
    if Eof(f) then Break;
    ReadLn(f, recTxt);
    if Eof(f) then Break;
    ReadLn(f, camTxt);
    if Eof(f) then Break;
    ReadLn(f, estado);
    if Eof(f) then Break;
    ReadLn(f, linea);
    if not TextoAEntero(linea, jornadaVenta) then jornadaVenta := 1;
    if Eof(f) then Break;
    ReadLn(f, cerradaTxt);
    if Eof(f) then Break;
    ReadLn(f, linea);
    if not TextoAEntero(linea, cantItems) then cantItems := 0;

    if not TextoAReal(totTxt, tot) then tot := 0.0;
    if not TextoAReal(recTxt, rec) then rec := 0.0;
    if not TextoAReal(camTxt, cam) then cam := 0.0;

    nuevaVenta := TVenta.Create(cod, jornadaVenta);

    for j := 1 to cantItems do
    begin
      if Eof(f) then Break;
      ReadLn(f, codProd);
      if Eof(f) then Break;
      ReadLn(f, nomProd);
      if Eof(f) then Break;
      ReadLn(f, precProdTxt);
      if Eof(f) then Break;
      ReadLn(f, unidProdTxt);

      if not TextoAReal(precProdTxt, precProd) then precProd := 0.0;
      if (not TextoAEntero(unidProdTxt, unidades)) or (unidades < 1) then unidades := 1;
      nuevaVenta.CargarItemDirecto(codProd, nomProd, precProd, unidades);
    end;

    nuevaVenta.CargarDatosArchivo(
      cod, fecha, metodo, tot, rec, cam, estado, jornadaVenta, (Trim(cerradaTxt) = 'SI')
    );

    FTotalVentas := FTotalVentas + 1;
    FVentas[FTotalVentas] := nuevaVenta;
  end;

  CloseFile(f);
end;

procedure TGestorCaja.GuardarCierres;
var
  f: TextFile;
  i: Integer;
  c: TCierreCaja;
begin
  AssignFile(f, FArchivoCierres);
  Rewrite(f);
  WriteLn(f, FTotalCierres);
  WriteLn(f, FUltimoNumeroCierre);

  for i := 1 to FTotalCierres do
  begin
    c := FCierres[i];
    WriteLn(f, c.ObtenerCodigo);
    WriteLn(f, c.ObtenerNumeroJornada);
    WriteLn(f, c.ObtenerFechaHora);
    WriteLn(f, c.ObtenerVentasVigentes);
    WriteLn(f, c.ObtenerVentasAnuladas);
    WriteLn(f, RealATexto(c.ObtenerTotalIngresos));
    WriteLn(f, RealATexto(c.ObtenerTotalEfectivo));
    WriteLn(f, RealATexto(c.ObtenerTotalTransferencia));
  end;

  CloseFile(f);
end;

procedure TGestorCaja.CargarCierres;
var
  f: TextFile;
  linea, cod, fecha, totIngTxt, totEfecTxt, totTransTxt: String;
  cantCierres, ultimoNum, jornada, vig, anu, i: Integer;
  totIng, totEfec, totTrans: Double;
begin
  if not FileExists(FArchivoCierres) then
    Exit;

  AssignFile(f, FArchivoCierres);
  Reset(f);

  if Eof(f) then
  begin
    CloseFile(f);
    Exit;
  end;

  ReadLn(f, linea);
  if not TextoAEntero(linea, cantCierres) then
  begin
    CloseFile(f);
    Exit;
  end;

  if not Eof(f) then
  begin
    ReadLn(f, linea);
    if not TextoAEntero(linea, ultimoNum) then
      ultimoNum := cantCierres;
  end
  else
    ultimoNum := cantCierres;

  FUltimoNumeroCierre := ultimoNum;

  for i := 1 to cantCierres do
  begin
    if Eof(f) or (FTotalCierres >= MAX_CIERRES) then
      Break;

    ReadLn(f, cod);
    if Eof(f) then Break;
    ReadLn(f, linea);
    if not TextoAEntero(linea, jornada) then jornada := i;
    if Eof(f) then Break;
    ReadLn(f, fecha);
    if Eof(f) then Break;
    ReadLn(f, linea);
    if not TextoAEntero(linea, vig) then vig := 0;
    if Eof(f) then Break;
    ReadLn(f, linea);
    if not TextoAEntero(linea, anu) then anu := 0;
    if Eof(f) then Break;
    ReadLn(f, totIngTxt);
    if Eof(f) then Break;
    ReadLn(f, totEfecTxt);
    if Eof(f) then Break;
    ReadLn(f, totTransTxt);

    if not TextoAReal(totIngTxt, totIng) then totIng := 0.0;
    if not TextoAReal(totEfecTxt, totEfec) then totEfec := 0.0;
    if not TextoAReal(totTransTxt, totTrans) then totTrans := 0.0;

    FTotalCierres := FTotalCierres + 1;
    FCierres[FTotalCierres] := TCierreCaja.Create(
      cod, jornada, fecha, vig, anu, totIng, totEfec, totTrans
    );

    if jornada >= FJornadaActual then
      FJornadaActual := jornada + 1;
  end;

  CloseFile(f);
end;

{ ============================================================================
  1. Administracion de productos
  ============================================================================ }

function TGestorCaja.AgregarProducto(nombre: String; precioTxt: String; var mensajeError: String): Boolean;
var
  nomLimpio, nuevoCod: String;
  precio: Double;
  i: Integer;
begin
  nomLimpio := LimpiarTexto(nombre);
  if nomLimpio = '' then
  begin
    mensajeError := 'Por favor, ingrese el nombre del producto.';
    AgregarProducto := False;
    Exit;
  end;

  if (not TextoAReal(precioTxt, precio)) or (precio <= 0.0) or (precio > 1000000.0) then
  begin
    mensajeError := 'Ingrese un precio valido mayor a Bs. 0.00 (por ejemplo: 12.50).';
    AgregarProducto := False;
    Exit;
  end;

  if FTotalProductos >= MAX_PRODUCTOS then
  begin
    mensajeError := 'El catalogo alcanzo la capacidad maxima de productos.';
    AgregarProducto := False;
    Exit;
  end;

  for i := 1 to FTotalProductos do
  begin
    if UpperCase(FProductos[i].ObtenerNombre) = UpperCase(nomLimpio) then
    begin
      mensajeError := 'Ya existe un producto llamado "' + nomLimpio +
        '" en el catalogo (' + FProductos[i].ObtenerCodigo + '). Puede modificar su precio.';
      AgregarProducto := False;
      Exit;
    end;
  end;

  FUltimoNumeroProducto := FUltimoNumeroProducto + 1;
  nuevoCod := GenerarCodigo('P', FUltimoNumeroProducto, 3);

  FTotalProductos := FTotalProductos + 1;
  FProductos[FTotalProductos] := TProducto.Create(nuevoCod, nomLimpio, precio);
  GuardarProductos;

  mensajeError := '';
  AgregarProducto := True;
end;

function TGestorCaja.ModificarPrecioProducto(indice: Integer; nuevoPrecioTxt: String; var mensajeError: String): Boolean;
var
  nuevoPrecio: Double;
begin
  if (indice < 1) or (indice > FTotalProductos) then
  begin
    mensajeError := 'Seleccione primero un producto del catalogo para modificar su precio.';
    ModificarPrecioProducto := False;
    Exit;
  end;

  if (not TextoAReal(nuevoPrecioTxt, nuevoPrecio)) or (nuevoPrecio <= 0.0) or (nuevoPrecio > 1000000.0) then
  begin
    mensajeError := 'El nuevo precio debe ser un numero valido mayor a Bs. 0.00.';
    ModificarPrecioProducto := False;
    Exit;
  end;

  FProductos[indice].ModificarPrecio(nuevoPrecio);
  GuardarProductos;
  mensajeError := '';
  ModificarPrecioProducto := True;
end;

function TGestorCaja.EliminarProducto(indice: Integer; var mensajeError: String): Boolean;
var
  i: Integer;
begin
  if (indice < 1) or (indice > FTotalProductos) then
  begin
    mensajeError := 'Seleccione primero un producto del catalogo para eliminarlo.';
    EliminarProducto := False;
    Exit;
  end;

  FProductos[indice].Free;
  for i := indice to FTotalProductos - 1 do
    FProductos[i] := FProductos[i + 1];

  FProductos[FTotalProductos] := nil;
  FTotalProductos := FTotalProductos - 1;
  GuardarProductos;

  mensajeError := '';
  EliminarProducto := True;
end;

function TGestorCaja.ObtenerTotalProductos: Integer;
begin
  ObtenerTotalProductos := FTotalProductos;
end;

function TGestorCaja.ObtenerProducto(indice: Integer): TProducto;
begin
  if (indice >= 1) and (indice <= FTotalProductos) then
    ObtenerProducto := FProductos[indice]
  else
    ObtenerProducto := nil;
end;

{ ============================================================================
  2. Realizacion de ventas (preparacion)
  ============================================================================ }

function TGestorCaja.ObtenerVentaEnPreparacion: TVenta;
begin
  ObtenerVentaEnPreparacion := FVentaEnPreparacion;
end;

function TGestorCaja.AgregarProductoAVentaActual(indiceProducto: Integer; unidadesTxt: String; var mensajeError: String): Boolean;
var
  prod: TProducto;
  unidades: Integer;
begin
  if FTotalProductos = 0 then
  begin
    mensajeError := 'No hay productos en el catalogo. Registre al menos un producto primero.';
    AgregarProductoAVentaActual := False;
    Exit;
  end;

  prod := ObtenerProducto(indiceProducto);
  if prod = nil then
  begin
    mensajeError := 'Seleccione un producto valido en la seccion de Ventas.';
    AgregarProductoAVentaActual := False;
    Exit;
  end;

  if (not TextoAEntero(unidadesTxt, unidades)) or (unidades <= 0) then
  begin
    mensajeError := 'Ingrese una cantidad de unidades entera mayor o igual a 1.';
    AgregarProductoAVentaActual := False;
    Exit;
  end;

  AgregarProductoAVentaActual := FVentaEnPreparacion.AgregarProducto(prod, unidades, mensajeError);
end;

function TGestorCaja.QuitarItemDeVentaActual(indiceItem: Integer; var mensajeError: String): Boolean;
begin
  if FVentaEnPreparacion.ObtenerCantidadItems = 0 then
  begin
    mensajeError := 'La venta actual no tiene productos para quitar.';
    QuitarItemDeVentaActual := False;
    Exit;
  end;

  if not FVentaEnPreparacion.RemoverItemEnPosicion(indiceItem) then
  begin
    mensajeError := 'Seleccione en la lista de la venta actual el producto que desea quitar.';
    QuitarItemDeVentaActual := False;
    Exit;
  end;

  mensajeError := '';
  QuitarItemDeVentaActual := True;
end;

function TGestorCaja.PromediarProductoVentaActual(indiceItem: Integer; var mensajeError: String): Boolean;
var
  item: TItemVenta;
  codigo: String;
  i, j: Integer;
begin
  item := FVentaEnPreparacion.ObtenerItem(indiceItem);
  if item = nil then
  begin
    mensajeError := 'Seleccione en la lista de la venta actual una linea del producto a promediar.';
    PromediarProductoVentaActual := False;
    Exit;
  end;
  codigo := item.ObtenerCodigoProducto;

  if not FVentaEnPreparacion.PromediarProducto(indiceItem, mensajeError) then
  begin
    PromediarProductoVentaActual := False;
    Exit;
  end;

  { Actualizar tambien el precio del catalogo con el precio promedio }
  for i := 1 to FVentaEnPreparacion.ObtenerCantidadItems do
    if FVentaEnPreparacion.ObtenerItem(i).ObtenerCodigoProducto = codigo then
    begin
      for j := 1 to FTotalProductos do
        if FProductos[j].ObtenerCodigo = codigo then
        begin
          FProductos[j].ModificarPrecio(FVentaEnPreparacion.ObtenerItem(i).ObtenerPrecioUnitario);
          GuardarProductos;
        end;
      Break;
    end;

  PromediarProductoVentaActual := True;
end;

procedure TGestorCaja.VaciarVentaActual;
begin
  FVentaEnPreparacion.VaciarItems;
end;

{ ============================================================================
  3. Confirmacion de venta y metodos de pago
  ============================================================================ }

function TGestorCaja.ConfirmarVentaActual(esEfectivo: Boolean; montoRecibidoTxt: String;
  var cambioCalculado: Double; var codigoGenerado: String; var mensajeError: String): Boolean;
var
  montoEntregado: Double;
  nuevoCod, fechaHora: String;
  exito: Boolean;
begin
  cambioCalculado := 0.0;
  codigoGenerado := '';

  if FVentaEnPreparacion.ObtenerCantidadItems = 0 then
  begin
    mensajeError := 'Agregue al menos un producto antes de confirmar la venta.';
    ConfirmarVentaActual := False;
    Exit;
  end;

  if FTotalVentas >= MAX_VENTAS then
  begin
    mensajeError := 'Se alcanzo la capacidad maxima del historial de ventas.';
    ConfirmarVentaActual := False;
    Exit;
  end;

  nuevoCod := GenerarCodigo('V', FUltimoNumeroVenta + 1, 4);
  fechaHora := ObtenerFechaHoraActual;

  if esEfectivo then
  begin
    if (not TextoAReal(montoRecibidoTxt, montoEntregado)) or (montoEntregado <= 0.0) then
    begin
      mensajeError := 'Ingrese un monto en efectivo valido entregado por el cliente.';
      ConfirmarVentaActual := False;
      Exit;
    end;
    exito := FVentaEnPreparacion.ConfirmarEfectivo(nuevoCod, fechaHora, montoEntregado, mensajeError);
  end
  else
  begin
    exito := FVentaEnPreparacion.ConfirmarTransferencia(nuevoCod, fechaHora, mensajeError);
  end;

  if not exito then
  begin
    ConfirmarVentaActual := False;
    Exit;
  end;

  FUltimoNumeroVenta := FUltimoNumeroVenta + 1;
  cambioCalculado := FVentaEnPreparacion.ObtenerCambio;
  codigoGenerado := nuevoCod;

  FTotalVentas := FTotalVentas + 1;
  FVentas[FTotalVentas] := FVentaEnPreparacion;

  { Crear una nueva venta vacia para el siguiente cliente }
  FVentaEnPreparacion := TVenta.Create('EN_PREPARACION', FJornadaActual);

  GuardarVentas;
  ConfirmarVentaActual := True;
end;

{ ============================================================================
  4 y 5. Historial de ventas y anulacion
  ============================================================================ }

function TGestorCaja.ObtenerTotalVentas: Integer;
begin
  ObtenerTotalVentas := FTotalVentas;
end;

function TGestorCaja.ObtenerVenta(indice: Integer): TVenta;
begin
  if (indice >= 1) and (indice <= FTotalVentas) then
    ObtenerVenta := FVentas[indice]
  else
    ObtenerVenta := nil;
end;

function TGestorCaja.AnularVentaHistorial(indice: Integer; var mensajeError: String): Boolean;
var
  v: TVenta;
begin
  v := ObtenerVenta(indice);
  if v = nil then
  begin
    mensajeError := 'Seleccione primero una venta del historial para anularla.';
    AnularVentaHistorial := False;
    Exit;
  end;

  if not v.EsVigente then
  begin
    mensajeError := 'La venta ' + v.ObtenerCodigo + ' ya fue ANULADA anteriormente.';
    AnularVentaHistorial := False;
    Exit;
  end;

  if v.EstaCerrada then
  begin
    mensajeError := 'No se puede anular la venta ' + v.ObtenerCodigo +
      ' porque pertenece a una jornada que ya fue cerrada.';
    AnularVentaHistorial := False;
    Exit;
  end;

  v.AnularVenta;
  GuardarVentas;
  mensajeError := '';
  AnularVentaHistorial := True;
end;

procedure TGestorCaja.GenerarDetalleVenta(indice: Integer; lineas: TStrings);
var
  v: TVenta;
  item: TItemVenta;
  i: Integer;
  jornadaTxt, estadoJornada: String;
begin
  lineas.Clear;
  v := ObtenerVenta(indice);
  if v = nil then
  begin
    lineas.Add('Seleccione una venta de la lista para ver sus detalles.');
    Exit;
  end;

  Str(v.ObtenerNumeroJornada, jornadaTxt);
  if v.EstaCerrada then
    estadoJornada := 'Cerrada'
  else
    estadoJornada := 'Abierta';

  lineas.Add('================================================');
  lineas.Add('DETALLE DE VENTA: ' + v.ObtenerCodigo + '  [' + v.ObtenerEstado + ']');
  lineas.Add('================================================');
  lineas.Add('Fecha y hora : ' + v.ObtenerFechaHora);
  lineas.Add('Jornada      : #' + jornadaTxt + ' (' + estadoJornada + ')');
  lineas.Add('Metodo pago  : ' + v.ObtenerMetodoPago);
  lineas.Add('------------------------------------------------');
  lineas.Add('PRODUCTOS INCLUIDOS:');
  for i := 1 to v.ObtenerCantidadItems do
  begin
    item := v.ObtenerItem(i);
    lineas.Add('  ' + item.ObtenerLineaDetalle);
  end;
  lineas.Add('------------------------------------------------');
  lineas.Add('IMPORTE TOTAL  : ' + MonedaTexto(v.ObtenerTotal));
  if v.ObtenerMetodoPago = METODO_EFECTIVO then
  begin
    lineas.Add('Efectivo recib.: ' + MonedaTexto(v.ObtenerMontoRecibido));
    lineas.Add('Cambio devuelto: ' + MonedaTexto(v.ObtenerCambio));
  end;
  if not v.EsVigente then
    lineas.Add('NOTA: Operacion ANULADA (excluida de los ingresos).');
end;

{ ============================================================================
  6. Cierre de ventas del dia
  ============================================================================ }

function TGestorCaja.ObtenerJornadaActual: Integer;
begin
  ObtenerJornadaActual := FJornadaActual;
end;

function TGestorCaja.ContarOperacionesJornadaActual: Integer;
var
  i, contador: Integer;
begin
  contador := 0;
  for i := 1 to FTotalVentas do
  begin
    if (FVentas[i].ObtenerNumeroJornada = FJornadaActual) and (not FVentas[i].EstaCerrada) then
      contador := contador + 1;
  end;
  ContarOperacionesJornadaActual := contador;
end;

procedure TGestorCaja.GenerarResumenJornadaActual(lineas: TStrings);
var
  i, vig, anu: Integer;
  totIngresos, totEfectivo, totTransferencia: Double;
  v: TVenta;
  jornadaTxt, vigTxt, anuTxt, totOpTxt: String;
begin
  lineas.Clear;
  vig := 0;
  anu := 0;
  totIngresos := 0.0;
  totEfectivo := 0.0;
  totTransferencia := 0.0;

  for i := 1 to FTotalVentas do
  begin
    v := FVentas[i];
    if (v.ObtenerNumeroJornada = FJornadaActual) and (not v.EstaCerrada) then
    begin
      if v.EsVigente then
      begin
        vig := vig + 1;
        totIngresos := totIngresos + v.ObtenerTotal;
        if v.ObtenerMetodoPago = METODO_EFECTIVO then
          totEfectivo := totEfectivo + v.ObtenerTotal
        else
          totTransferencia := totTransferencia + v.ObtenerTotal;
      end
      else
        anu := anu + 1;
    end;
  end;

  Str(FJornadaActual, jornadaTxt);
  Str(vig, vigTxt);
  Str(anu, anuTxt);
  Str(vig + anu, totOpTxt);

  lineas.Add('=== RESUMEN PARCIAL - JORNADA ACTUAL #' + jornadaTxt + ' (ABIERTA) ===');
  lineas.Add('Operaciones registradas en la jornada : ' + totOpTxt);
  lineas.Add('Cantidad de ventas realizadas vigentes: ' + vigTxt);
  lineas.Add('Cantidad de ventas anuladas           : ' + anuTxt);
  lineas.Add('-------------------------------------------------------');
  lineas.Add('Total recibido en Efectivo            : ' + MonedaTexto(totEfectivo));
  lineas.Add('Total recibido por Transferencia      : ' + MonedaTexto(totTransferencia));
  lineas.Add('TOTAL INGRESOS POR VENTAS VIGENTES    : ' + MonedaTexto(totIngresos));
  lineas.Add('-------------------------------------------------------');
  lineas.Add('DETALLE DE OPERACIONES DE LA JORNADA ACTUAL:');

  if (vig + anu) = 0 then
    lineas.Add('  (Aun no se registraron ventas en esta jornada)')
  else
  begin
    for i := 1 to FTotalVentas do
    begin
      v := FVentas[i];
      if (v.ObtenerNumeroJornada = FJornadaActual) and (not v.EstaCerrada) then
      begin
        lineas.Add('  ' + v.ObtenerCodigo + ' | ' + v.ObtenerFechaHora + ' | ' +
          v.ObtenerMetodoPago + ' | ' + MonedaTexto(v.ObtenerTotal) +
          ' | ' + v.ObtenerEstado + ' | ' + v.ObtenerResumenProductosCorto);
      end;
    end;
  end;
end;

function TGestorCaja.CerrarJornadaActual(var codigoCierre: String; var mensajeError: String): Boolean;
var
  i, vig, anu: Integer;
  totIngresos, totEfectivo, totTransferencia: Double;
  v: TVenta;
  nuevoCierre: TCierreCaja;
begin
  codigoCierre := '';

  if ContarOperacionesJornadaActual = 0 then
  begin
    mensajeError := 'No hay ventas registradas en la jornada actual para realizar el cierre. ' +
      'Si ya cerro la jornada anteriormente, registre nuevas ventas antes de volver a cerrar.';
    CerrarJornadaActual := False;
    Exit;
  end;

  if FTotalCierres >= MAX_CIERRES then
  begin
    mensajeError := 'Se alcanzo la capacidad maxima de cierres guardados.';
    CerrarJornadaActual := False;
    Exit;
  end;

  vig := 0;
  anu := 0;
  totIngresos := 0.0;
  totEfectivo := 0.0;
  totTransferencia := 0.0;

  for i := 1 to FTotalVentas do
  begin
    v := FVentas[i];
    if (v.ObtenerNumeroJornada = FJornadaActual) and (not v.EstaCerrada) then
    begin
      if v.EsVigente then
      begin
        vig := vig + 1;
        totIngresos := totIngresos + v.ObtenerTotal;
        if v.ObtenerMetodoPago = METODO_EFECTIVO then
          totEfectivo := totEfectivo + v.ObtenerTotal
        else
          totTransferencia := totTransferencia + v.ObtenerTotal;
      end
      else
        anu := anu + 1;

      v.MarcarJornadaCerrada;
    end;
  end;

  FUltimoNumeroCierre := FUltimoNumeroCierre + 1;
  codigoCierre := GenerarCodigo('C', FUltimoNumeroCierre, 3);

  nuevoCierre := TCierreCaja.Create(
    codigoCierre,
    FJornadaActual,
    ObtenerFechaHoraActual,
    vig,
    anu,
    totIngresos,
    totEfectivo,
    totTransferencia
  );

  FTotalCierres := FTotalCierres + 1;
  FCierres[FTotalCierres] := nuevoCierre;

  { Iniciar nueva jornada limpia sin perder el historial anterior }
  FJornadaActual := FJornadaActual + 1;
  FVentaEnPreparacion.Free;
  FVentaEnPreparacion := TVenta.Create('EN_PREPARACION', FJornadaActual);

  GuardarVentas;
  GuardarCierres;

  mensajeError := '';
  CerrarJornadaActual := True;
end;

function TGestorCaja.ObtenerTotalCierres: Integer;
begin
  ObtenerTotalCierres := FTotalCierres;
end;

function TGestorCaja.ObtenerCierre(indice: Integer): TCierreCaja;
begin
  if (indice >= 1) and (indice <= FTotalCierres) then
    ObtenerCierre := FCierres[indice]
  else
    ObtenerCierre := nil;
end;

procedure TGestorCaja.GenerarDetalleCierreGuardado(indice: Integer; lineas: TStrings);
var
  c: TCierreCaja;
  v: TVenta;
  i: Integer;
  jornadaTxt, vigTxt, anuTxt, totOpTxt: String;
begin
  lineas.Clear;
  c := ObtenerCierre(indice);
  if c = nil then
  begin
    lineas.Add('Seleccione un cierre guardado para consultar su reporte.');
    Exit;
  end;

  Str(c.ObtenerNumeroJornada, jornadaTxt);
  Str(c.ObtenerVentasVigentes, vigTxt);
  Str(c.ObtenerVentasAnuladas, anuTxt);
  Str(c.ObtenerTotalOperaciones, totOpTxt);

  lineas.Add('=== CIERRE DE CAJA GUARDADO: ' + c.ObtenerCodigo + ' (JORNADA #' + jornadaTxt + ') ===');
  lineas.Add('Fecha y hora de cierre                : ' + c.ObtenerFechaHora);
  lineas.Add('Operaciones totales del dia/jornada   : ' + totOpTxt);
  lineas.Add('Cantidad de ventas realizadas vigentes: ' + vigTxt);
  lineas.Add('Cantidad de ventas anuladas           : ' + anuTxt);
  lineas.Add('-------------------------------------------------------');
  lineas.Add('Total recibido en Efectivo            : ' + MonedaTexto(c.ObtenerTotalEfectivo));
  lineas.Add('Total recibido por Transferencia      : ' + MonedaTexto(c.ObtenerTotalTransferencia));
  lineas.Add('TOTAL INGRESOS POR VENTAS VIGENTES    : ' + MonedaTexto(c.ObtenerTotalIngresos));
  lineas.Add('-------------------------------------------------------');
  lineas.Add('DETALLE DE OPERACIONES DE ESTA JORNADA:');

  for i := 1 to FTotalVentas do
  begin
    v := FVentas[i];
    if v.ObtenerNumeroJornada = c.ObtenerNumeroJornada then
    begin
      lineas.Add('  ' + v.ObtenerCodigo + ' | ' + v.ObtenerFechaHora + ' | ' +
        v.ObtenerMetodoPago + ' | ' + MonedaTexto(v.ObtenerTotal) +
        ' | ' + v.ObtenerEstado + ' | ' + v.ObtenerResumenProductosCorto);
    end;
  end;
end;

end.
