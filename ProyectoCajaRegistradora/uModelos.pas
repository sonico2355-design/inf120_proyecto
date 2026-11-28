unit uModelos;

{$mode objfpc}{$H+}

interface

uses
  SysUtils;

const
  MAX_PRODUCTOS = 500;
  MAX_ITEMS_VENTA = 100;
  MAX_VENTAS = 2000;
  MAX_CIERRES = 500;

  METODO_EFECTIVO = 'EFECTIVO';
  METODO_TRANSFERENCIA = 'TRANSFERENCIA';

  ESTADO_VIGENTE = 'VIGENTE';
  ESTADO_ANULADA = 'ANULADA';

{ Funciones auxiliares sencillas para numeros, moneda y textos }
function RedondearMoneda(valor: Double): Double;
function RealATexto(valor: Double): String;
function MonedaTexto(valor: Double): String;
function TextoAReal(texto: String; var valor: Double): Boolean;
function TextoAEntero(texto: String; var valor: Integer): Boolean;
function GenerarCodigo(prefijo: String; numero: Integer; digitos: Integer): String;
function LimpiarTexto(texto: String): String;

type
  { ==========================================================================
    CLASE TProducto
    Representa un producto del catalogo (SIN control de stock ni inventario).
    ========================================================================== }
  TProducto = class
  private
    FCodigo: String;
    FNombre: String;
    FPrecio: Double;
  public
    constructor Create(unCodigo: String; unNombre: String; unPrecio: Double);
    function ObtenerCodigo: String;
    function ObtenerNombre: String;
    function ObtenerPrecio: Double;
    procedure ModificarPrecio(nuevoPrecio: Double);
    function ObtenerResumenCatalogo: String;
  end;

  { ==========================================================================
    CLASE TItemVenta
    Representa un renglon dentro de una venta (guarda copia del nombre y precio
    al momento de venderse; las unidades son solo para multiplicar el importe).
    ========================================================================== }
  TItemVenta = class
  private
    FCodigoProducto: String;
    FNombreProducto: String;
    FPrecioUnitario: Double;
    FUnidadesCobro: Integer; // Unidades cobradas al cliente (NO es inventario)
    FSubtotal: Double;
    procedure RecalcularSubtotal;
  public
    constructor Create(unCodProd: String; unNomProd: String; unPrecio: Double; unasUnidades: Integer);
    function ObtenerCodigoProducto: String;
    function ObtenerNombreProducto: String;
    function ObtenerPrecioUnitario: Double;
    function ObtenerUnidadesCobro: Integer;
    function ObtenerSubtotal: Double;
    procedure SumarUnidadesCobro(cantidadExtra: Integer);
    function ObtenerLineaDetalle: String;
  end;

  { ==========================================================================
    CLASE TVenta
    Representa una operacion de venta con sus productos, pago y estado.
    ========================================================================== }
  TVenta = class
  private
    FCodigo: String;
    FFechaHora: String;
    FMetodoPago: String;
    FItems: array[1..MAX_ITEMS_VENTA] of TItemVenta;
    FCantidadItems: Integer;
    FTotal: Double;
    FMontoRecibido: Double;
    FCambio: Double;
    FEstado: String;
    FNumeroJornada: Integer;
    FCerrada: Boolean;
    procedure RecalcularTotal;
  public
    constructor Create(unCodigo: String; unaJornada: Integer);
    destructor Destroy; override;

    { Operaciones durante la preparacion de la venta }
    function AgregarProducto(prod: TProducto; unidades: Integer; var mensajeError: String): Boolean;
    procedure CargarItemDirecto(unCodProd: String; unNomProd: String; unPrecio: Double; unasUnidades: Integer);
    function RemoverItemEnPosicion(posicion: Integer): Boolean;
    function PromediarProducto(posicion: Integer; var mensajeError: String): Boolean;
    procedure VaciarItems;

    { Confirmacion, carga desde archivo y anulacion }
    function ConfirmarEfectivo(unCodigo: String; unaFechaHora: String; montoEntregado: Double; var mensajeError: String): Boolean;
    function ConfirmarTransferencia(unCodigo: String; unaFechaHora: String; var mensajeError: String): Boolean;
    procedure CargarDatosArchivo(unCodigo, unaFechaHora, unMetodo: String;
      unTotal, unRecibido, unCambio: Double; unEstado: String;
      unaJornada: Integer; estaCerrada: Boolean);
    procedure AnularVenta;
    procedure MarcarJornadaCerrada;

    { Consultas }
    function ObtenerCodigo: String;
    function ObtenerFechaHora: String;
    function ObtenerMetodoPago: String;
    function ObtenerCantidadItems: Integer;
    function ObtenerItem(posicion: Integer): TItemVenta;
    function ObtenerTotal: Double;
    function ObtenerMontoRecibido: Double;
    function ObtenerCambio: Double;
    function ObtenerEstado: String;
    function ObtenerNumeroJornada: Integer;
    function EstaCerrada: Boolean;
    function EsVigente: Boolean;
    function ObtenerResumenProductosCorto: String;
    function ObtenerLineaHistorial: String;
  end;

  { ==========================================================================
    CLASE TCierreCaja
    Representa el resumen permanente de cierre de una jornada de trabajo.
    ========================================================================== }
  TCierreCaja = class
  private
    FCodigo: String;
    FNumeroJornada: Integer;
    FFechaHora: String;
    FVentasVigentes: Integer;
    FVentasAnuladas: Integer;
    FTotalIngresos: Double;
    FTotalEfectivo: Double;
    FTotalTransferencia: Double;
  public
    constructor Create(unCodigo: String; unaJornada: Integer; unaFechaHora: String;
      cantVigentes, cantAnuladas: Integer;
      totIngresos, totEfectivo, totTransferencia: Double);
    function ObtenerCodigo: String;
    function ObtenerNumeroJornada: Integer;
    function ObtenerFechaHora: String;
    function ObtenerVentasVigentes: Integer;
    function ObtenerVentasAnuladas: Integer;
    function ObtenerTotalOperaciones: Integer;
    function ObtenerTotalIngresos: Double;
    function ObtenerTotalEfectivo: Double;
    function ObtenerTotalTransferencia: Double;
    function ObtenerLineaResumen: String;
  end;

implementation

{ ============================================================================
  Implementacion de funciones auxiliares
  ============================================================================ }

function RedondearMoneda(valor: Double): Double;
begin
  RedondearMoneda := Round(valor * 100.0) / 100.0;
end;

function RealATexto(valor: Double): String;
var
  s: String;
begin
  Str(RedondearMoneda(valor):0:2, s);
  RealATexto := s;
end;

function MonedaTexto(valor: Double): String;
begin
  MonedaTexto := 'Bs. ' + RealATexto(valor);
end;

function TextoAReal(texto: String; var valor: Double): Boolean;
var
  limpio: String;
  i, codigoError: Integer;
begin
  limpio := Trim(texto);
  if limpio = '' then
  begin
    valor := 0.0;
    TextoAReal := False;
    Exit;
  end;

  { Permitir tanto coma como punto decimal }
  for i := 1 to Length(limpio) do
  begin
    if limpio[i] = ',' then
      limpio[i] := '.';
  end;

  Val(limpio, valor, codigoError);
  if codigoError = 0 then
  begin
    valor := RedondearMoneda(valor);
    TextoAReal := True;
  end
  else
  begin
    valor := 0.0;
    TextoAReal := False;
  end;
end;

function TextoAEntero(texto: String; var valor: Integer): Boolean;
var
  limpio: String;
  codigoError: Integer;
begin
  limpio := Trim(texto);
  if limpio = '' then
  begin
    valor := 0;
    TextoAEntero := False;
    Exit;
  end;

  Val(limpio, valor, codigoError);
  TextoAEntero := (codigoError = 0);
end;

function GenerarCodigo(prefijo: String; numero: Integer; digitos: Integer): String;
var
  numTxt: String;
begin
  Str(numero, numTxt);
  while Length(numTxt) < digitos do
    numTxt := '0' + numTxt;
  GenerarCodigo := prefijo + numTxt;
end;

function LimpiarTexto(texto: String): String;
var
  s: String;
  i: Integer;
begin
  s := Trim(texto);
  { Evitar saltos de linea accidentales dentro de nombres }
  for i := 1 to Length(s) do
  begin
    if (s[i] = #13) or (s[i] = #10) then
      s[i] := ' ';
  end;
  LimpiarTexto := Trim(s);
end;

{ ============================================================================
  Implementacion de TProducto
  ============================================================================ }

constructor TProducto.Create(unCodigo: String; unNombre: String; unPrecio: Double);
begin
  FCodigo := LimpiarTexto(unCodigo);
  FNombre := LimpiarTexto(unNombre);
  FPrecio := RedondearMoneda(unPrecio);
end;

function TProducto.ObtenerCodigo: String;
begin
  ObtenerCodigo := FCodigo;
end;

function TProducto.ObtenerNombre: String;
begin
  ObtenerNombre := FNombre;
end;

function TProducto.ObtenerPrecio: Double;
begin
  ObtenerPrecio := FPrecio;
end;

procedure TProducto.ModificarPrecio(nuevoPrecio: Double);
begin
  FPrecio := RedondearMoneda(nuevoPrecio);
end;

function TProducto.ObtenerResumenCatalogo: String;
var
  nombreAjustado: String;
begin
  nombreAjustado := FNombre;
  if Length(nombreAjustado) > 24 then
    nombreAjustado := Copy(nombreAjustado, 1, 21) + '...'
  else
    while Length(nombreAjustado) < 24 do
      nombreAjustado := nombreAjustado + ' ';

  ObtenerResumenCatalogo := FCodigo + ' | ' + nombreAjustado + ' | ' + MonedaTexto(FPrecio);
end;

{ ============================================================================
  Implementacion de TItemVenta
  ============================================================================ }

constructor TItemVenta.Create(unCodProd: String; unNomProd: String; unPrecio: Double; unasUnidades: Integer);
begin
  FCodigoProducto := LimpiarTexto(unCodProd);
  FNombreProducto := LimpiarTexto(unNomProd);
  FPrecioUnitario := RedondearMoneda(unPrecio);
  FUnidadesCobro := unasUnidades;
  RecalcularSubtotal;
end;

procedure TItemVenta.RecalcularSubtotal;
begin
  FSubtotal := RedondearMoneda(FPrecioUnitario * FUnidadesCobro);
end;

function TItemVenta.ObtenerCodigoProducto: String;
begin
  ObtenerCodigoProducto := FCodigoProducto;
end;

function TItemVenta.ObtenerNombreProducto: String;
begin
  ObtenerNombreProducto := FNombreProducto;
end;

function TItemVenta.ObtenerPrecioUnitario: Double;
begin
  ObtenerPrecioUnitario := FPrecioUnitario;
end;

function TItemVenta.ObtenerUnidadesCobro: Integer;
begin
  ObtenerUnidadesCobro := FUnidadesCobro;
end;

function TItemVenta.ObtenerSubtotal: Double;
begin
  ObtenerSubtotal := FSubtotal;
end;

procedure TItemVenta.SumarUnidadesCobro(cantidadExtra: Integer);
begin
  FUnidadesCobro := FUnidadesCobro + cantidadExtra;
  RecalcularSubtotal;
end;

function TItemVenta.ObtenerLineaDetalle: String;
var
  cantTxt: String;
begin
  Str(FUnidadesCobro, cantTxt);
  ObtenerLineaDetalle := '[' + FCodigoProducto + '] ' + FNombreProducto +
    ' | ' + cantTxt + ' x ' + MonedaTexto(FPrecioUnitario) +
    ' = ' + MonedaTexto(FSubtotal);
end;

{ ============================================================================
  Implementacion de TVenta
  ============================================================================ }

constructor TVenta.Create(unCodigo: String; unaJornada: Integer);
begin
  FCodigo := unCodigo;
  FFechaHora := '';
  FMetodoPago := METODO_EFECTIVO;
  FCantidadItems := 0;
  FTotal := 0.0;
  FMontoRecibido := 0.0;
  FCambio := 0.0;
  FEstado := ESTADO_VIGENTE;
  FNumeroJornada := unaJornada;
  FCerrada := False;
end;

destructor TVenta.Destroy;
begin
  VaciarItems;
  inherited Destroy;
end;

procedure TVenta.RecalcularTotal;
var
  i: Integer;
  suma: Double;
begin
  suma := 0.0;
  for i := 1 to FCantidadItems do
    suma := suma + FItems[i].ObtenerSubtotal;
  FTotal := RedondearMoneda(suma);
end;

function TVenta.AgregarProducto(prod: TProducto; unidades: Integer; var mensajeError: String): Boolean;
var
  i: Integer;
begin
  if prod = nil then
  begin
    mensajeError := 'Debe seleccionar un producto valido del catalogo.';
    AgregarProducto := False;
    Exit;
  end;

  if (unidades <= 0) or (unidades > 10000) then
  begin
    mensajeError := 'La cantidad de unidades debe ser un numero entero entre 1 y 10000.';
    AgregarProducto := False;
    Exit;
  end;

  { Si el producto ya esta en la venta actual con el MISMO precio, sumar las unidades.
    Si el precio es distinto, se crea otra linea (luego se pueden promediar). }
  for i := 1 to FCantidadItems do
  begin
    if (FItems[i].ObtenerCodigoProducto = prod.ObtenerCodigo) and
       (Round(FItems[i].ObtenerPrecioUnitario * 100.0) = Round(prod.ObtenerPrecio * 100.0)) then
    begin
      if (FItems[i].ObtenerUnidadesCobro + unidades) > 10000 then
      begin
        mensajeError := 'La cantidad total de ese producto supera el limite permitido por linea.';
        AgregarProducto := False;
        Exit;
      end;
      FItems[i].SumarUnidadesCobro(unidades);
      RecalcularTotal;
      mensajeError := '';
      AgregarProducto := True;
      Exit;
    end;
  end;

  if FCantidadItems >= MAX_ITEMS_VENTA then
  begin
    mensajeError := 'Se alcanzo el maximo de productos distintos permitidos en una sola venta.';
    AgregarProducto := False;
    Exit;
  end;

  FCantidadItems := FCantidadItems + 1;
  FItems[FCantidadItems] := TItemVenta.Create(
    prod.ObtenerCodigo,
    prod.ObtenerNombre,
    prod.ObtenerPrecio,
    unidades
  );
  RecalcularTotal;
  mensajeError := '';
  AgregarProducto := True;
end;

procedure TVenta.CargarItemDirecto(unCodProd: String; unNomProd: String; unPrecio: Double; unasUnidades: Integer);
begin
  if FCantidadItems < MAX_ITEMS_VENTA then
  begin
    FCantidadItems := FCantidadItems + 1;
    FItems[FCantidadItems] := TItemVenta.Create(unCodProd, unNomProd, unPrecio, unasUnidades);
    RecalcularTotal;
  end;
end;

function TVenta.RemoverItemEnPosicion(posicion: Integer): Boolean;
var
  i: Integer;
begin
  if (posicion < 1) or (posicion > FCantidadItems) then
  begin
    RemoverItemEnPosicion := False;
    Exit;
  end;

  FItems[posicion].Free;
  for i := posicion to FCantidadItems - 1 do
    FItems[i] := FItems[i + 1];

  FItems[FCantidadItems] := nil;
  FCantidadItems := FCantidadItems - 1;
  RecalcularTotal;
  RemoverItemEnPosicion := True;
end;

function TVenta.PromediarProducto(posicion: Integer; var mensajeError: String): Boolean;
var
  i, primera, lineas: Integer;
  codigo: String;
  unidades: Integer;
  centavosTotal: Int64;
  precioNuevo: Double;
  nuevoItem: TItemVenta;
begin
  PromediarProducto := False;
  if (posicion < 1) or (posicion > FCantidadItems) then
  begin
    mensajeError := 'Seleccione en la lista de la venta actual una linea del producto a promediar.';
    Exit;
  end;

  codigo := FItems[posicion].ObtenerCodigoProducto;
  primera := 0;
  lineas := 0;
  unidades := 0;
  centavosTotal := 0;

  for i := 1 to FCantidadItems do
    if FItems[i].ObtenerCodigoProducto = codigo then
    begin
      if primera = 0 then
        primera := i;
      lineas := lineas + 1;
      unidades := unidades + FItems[i].ObtenerUnidadesCobro;
      centavosTotal := centavosTotal + Round(FItems[i].ObtenerSubtotal * 100.0);
    end;

  if lineas < 2 then
  begin
    mensajeError := 'Ese producto tiene una sola linea (un solo precio); no hay nada que promediar.';
    Exit;
  end;

  { Promedio ponderado: total en centavos / unidades }
  precioNuevo := Round(centavosTotal / unidades) / 100.0;
  nuevoItem := TItemVenta.Create(codigo, FItems[primera].ObtenerNombreProducto,
    precioNuevo, unidades);

  { Se quitan las demas lineas del producto (de atras hacia adelante) }
  for i := FCantidadItems downto primera + 1 do
    if FItems[i].ObtenerCodigoProducto = codigo then
      RemoverItemEnPosicion(i);

  FItems[primera].Free;
  FItems[primera] := nuevoItem;
  RecalcularTotal;
  mensajeError := '';
  PromediarProducto := True;
end;

procedure TVenta.VaciarItems;
var
  i: Integer;
begin
  for i := 1 to FCantidadItems do
  begin
    FItems[i].Free;
    FItems[i] := nil;
  end;
  FCantidadItems := 0;
  FTotal := 0.0;
end;

function TVenta.ConfirmarEfectivo(unCodigo: String; unaFechaHora: String; montoEntregado: Double; var mensajeError: String): Boolean;
var
  centavosEntregado, centavosTotal: Int64;
begin
  if FCantidadItems = 0 then
  begin
    mensajeError := 'No puede confirmar una venta vacia. Agregue al menos un producto.';
    ConfirmarEfectivo := False;
    Exit;
  end;

  RecalcularTotal;
  centavosEntregado := Round(montoEntregado * 100.0);
  centavosTotal := Round(FTotal * 100.0);

  if centavosEntregado < centavosTotal then
  begin
    mensajeError := 'El importe recibido (' + MonedaTexto(montoEntregado) +
      ') es insuficiente para cubrir el total de ' + MonedaTexto(FTotal) + '.';
    ConfirmarEfectivo := False;
    Exit;
  end;

  FCodigo := unCodigo;
  FFechaHora := unaFechaHora;
  FMetodoPago := METODO_EFECTIVO;
  FMontoRecibido := RedondearMoneda(montoEntregado);
  FCambio := RedondearMoneda(FMontoRecibido - FTotal);
  FEstado := ESTADO_VIGENTE;
  mensajeError := '';
  ConfirmarEfectivo := True;
end;

function TVenta.ConfirmarTransferencia(unCodigo: String; unaFechaHora: String; var mensajeError: String): Boolean;
begin
  if FCantidadItems = 0 then
  begin
    mensajeError := 'No puede confirmar una venta vacia. Agregue al menos un producto.';
    ConfirmarTransferencia := False;
    Exit;
  end;

  RecalcularTotal;
  FCodigo := unCodigo;
  FFechaHora := unaFechaHora;
  FMetodoPago := METODO_TRANSFERENCIA;
  FMontoRecibido := FTotal;
  FCambio := 0.0;
  FEstado := ESTADO_VIGENTE;
  mensajeError := '';
  ConfirmarTransferencia := True;
end;

procedure TVenta.CargarDatosArchivo(unCodigo, unaFechaHora, unMetodo: String;
  unTotal, unRecibido, unCambio: Double; unEstado: String;
  unaJornada: Integer; estaCerrada: Boolean);
begin
  FCodigo := unCodigo;
  FFechaHora := unaFechaHora;
  FMetodoPago := unMetodo;
  FTotal := RedondearMoneda(unTotal);
  FMontoRecibido := RedondearMoneda(unRecibido);
  FCambio := RedondearMoneda(unCambio);
  FEstado := unEstado;
  FNumeroJornada := unaJornada;
  FCerrada := estaCerrada;
end;

procedure TVenta.AnularVenta;
begin
  FEstado := ESTADO_ANULADA;
end;

procedure TVenta.MarcarJornadaCerrada;
begin
  FCerrada := True;
end;

function TVenta.ObtenerCodigo: String;
begin
  ObtenerCodigo := FCodigo;
end;

function TVenta.ObtenerFechaHora: String;
begin
  ObtenerFechaHora := FFechaHora;
end;

function TVenta.ObtenerMetodoPago: String;
begin
  ObtenerMetodoPago := FMetodoPago;
end;

function TVenta.ObtenerCantidadItems: Integer;
begin
  ObtenerCantidadItems := FCantidadItems;
end;

function TVenta.ObtenerItem(posicion: Integer): TItemVenta;
begin
  if (posicion >= 1) and (posicion <= FCantidadItems) then
    ObtenerItem := FItems[posicion]
  else
    ObtenerItem := nil;
end;

function TVenta.ObtenerTotal: Double;
begin
  ObtenerTotal := FTotal;
end;

function TVenta.ObtenerMontoRecibido: Double;
begin
  ObtenerMontoRecibido := FMontoRecibido;
end;

function TVenta.ObtenerCambio: Double;
begin
  ObtenerCambio := FCambio;
end;

function TVenta.ObtenerEstado: String;
begin
  ObtenerEstado := FEstado;
end;

function TVenta.ObtenerNumeroJornada: Integer;
begin
  ObtenerNumeroJornada := FNumeroJornada;
end;

function TVenta.EstaCerrada: Boolean;
begin
  EstaCerrada := FCerrada;
end;

function TVenta.EsVigente: Boolean;
begin
  EsVigente := (FEstado = ESTADO_VIGENTE);
end;

function TVenta.ObtenerResumenProductosCorto: String;
var
  i: Integer;
  cantTxt, res: String;
begin
  res := '';
  for i := 1 to FCantidadItems do
  begin
    Str(FItems[i].ObtenerUnidadesCobro, cantTxt);
    if i > 1 then
      res := res + ', ';
    res := res + cantTxt + 'x ' + FItems[i].ObtenerNombreProducto;
  end;
  if Length(res) > 26 then
    res := Copy(res, 1, 23) + '...';
  ObtenerResumenProductosCorto := res;
end;

function TVenta.ObtenerLineaHistorial: String;
var
  metodoCorto: String;
begin
  if FMetodoPago = METODO_EFECTIVO then
    metodoCorto := 'Efectivo     '
  else
    metodoCorto := 'Transferencia';

  ObtenerLineaHistorial := FCodigo + ' | ' + FFechaHora + ' | ' +
    metodoCorto + ' | ' + MonedaTexto(FTotal) + ' | ' + FEstado;
end;

{ ============================================================================
  Implementacion de TCierreCaja
  ============================================================================ }

constructor TCierreCaja.Create(unCodigo: String; unaJornada: Integer; unaFechaHora: String;
  cantVigentes, cantAnuladas: Integer;
  totIngresos, totEfectivo, totTransferencia: Double);
begin
  FCodigo := unCodigo;
  FNumeroJornada := unaJornada;
  FFechaHora := unaFechaHora;
  FVentasVigentes := cantVigentes;
  FVentasAnuladas := cantAnuladas;
  FTotalIngresos := RedondearMoneda(totIngresos);
  FTotalEfectivo := RedondearMoneda(totEfectivo);
  FTotalTransferencia := RedondearMoneda(totTransferencia);
end;

function TCierreCaja.ObtenerCodigo: String;
begin
  ObtenerCodigo := FCodigo;
end;

function TCierreCaja.ObtenerNumeroJornada: Integer;
begin
  ObtenerNumeroJornada := FNumeroJornada;
end;

function TCierreCaja.ObtenerFechaHora: String;
begin
  ObtenerFechaHora := FFechaHora;
end;

function TCierreCaja.ObtenerVentasVigentes: Integer;
begin
  ObtenerVentasVigentes := FVentasVigentes;
end;

function TCierreCaja.ObtenerVentasAnuladas: Integer;
begin
  ObtenerVentasAnuladas := FVentasAnuladas;
end;

function TCierreCaja.ObtenerTotalOperaciones: Integer;
begin
  ObtenerTotalOperaciones := FVentasVigentes + FVentasAnuladas;
end;

function TCierreCaja.ObtenerTotalIngresos: Double;
begin
  ObtenerTotalIngresos := FTotalIngresos;
end;

function TCierreCaja.ObtenerTotalEfectivo: Double;
begin
  ObtenerTotalEfectivo := FTotalEfectivo;
end;

function TCierreCaja.ObtenerTotalTransferencia: Double;
begin
  ObtenerTotalTransferencia := FTotalTransferencia;
end;

function TCierreCaja.ObtenerLineaResumen: String;
var
  jornadaTxt, vigTxt: String;
begin
  Str(FNumeroJornada, jornadaTxt);
  Str(FVentasVigentes, vigTxt);
  ObtenerLineaResumen := FCodigo + ' (Jornada #' + jornadaTxt + ') | ' +
    FFechaHora + ' | Vigentes: ' + vigTxt + ' | Total: ' + MonedaTexto(FTotalIngresos);
end;

end.
