unit uPrincipal;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls,
  uModelos, uGestorCaja;

type

  { TfrmPrincipal }

  TfrmPrincipal = class(TForm)
    btnPromediar: TButton;
    { Seccion 1: Productos }
    grpProductos: TGroupBox;
    lblNombreProd: TLabel;
    edtNombreProd: TEdit;
    lblPrecioProd: TLabel;
    edtPrecioProd: TEdit;
    btnAgregarProd: TButton;
    btnModificarPrecio: TButton;
    btnEliminarProd: TButton;
    lblListaProd: TLabel;
    lstProductos: TListBox;

    { Seccion 2: Ventas }
    grpVentas: TGroupBox;
    lblSelProducto: TLabel;
    cmbProductoVenta: TComboBox;
    lblCantidadVenta: TLabel;
    edtCantidadVenta: TEdit;
    btnAgregarAVenta: TButton;
    btnQuitarDeVenta: TButton;
    lblDetalleActual: TLabel;
    lstVentaActual: TListBox;
    btnLimpiarVenta: TButton;
    lblTotalVenta: TLabel;
    lblMetodoPago: TLabel;
    rbEfectivo: TRadioButton;
    rbTransferencia: TRadioButton;
    lblMontoRecibido: TLabel;
    edtMontoRecibido: TEdit;
    lblCambio: TLabel;
    btnConfirmarVenta: TButton;

    { Seccion 3: Historial }
    grpHistorial: TGroupBox;
    lblListaHistorial: TLabel;
    lstHistorial: TListBox;
    lblDetalleHistorial: TLabel;
    memDetalleVenta: TMemo;
    btnAnularVenta: TButton;
    lblNotaAnular: TLabel;

    { Seccion 4: Cierre de caja }
    grpCierre: TGroupBox;
    lblJornadaActual: TLabel;
    btnResumenActual: TButton;
    btnCerrarJornada: TButton;
    lblCierresAnt: TLabel;
    lstCierres: TListBox;
    lblDetalleCierre: TLabel;
    memResumenCierre: TMemo;

    { Eventos del formulario y componentes }
    procedure btnPromediarClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure btnAgregarProdClick(Sender: TObject);
    procedure btnModificarPrecioClick(Sender: TObject);
    procedure btnEliminarProdClick(Sender: TObject);
    procedure grpCierreClick(Sender: TObject);
    procedure lstProductosClick(Sender: TObject);
    procedure btnAgregarAVentaClick(Sender: TObject);
    procedure btnQuitarDeVentaClick(Sender: TObject);
    procedure btnLimpiarVentaClick(Sender: TObject);
    procedure MetodoPagoClick(Sender: TObject);
    procedure edtMontoRecibidoChange(Sender: TObject);
    procedure btnConfirmarVentaClick(Sender: TObject);
    procedure lstHistorialClick(Sender: TObject);
    procedure btnAnularVentaClick(Sender: TObject);
    procedure btnResumenActualClick(Sender: TObject);
    procedure btnCerrarJornadaClick(Sender: TObject);
    procedure lstCierresClick(Sender: TObject);
  private
    FGestor: TGestorCaja;
    procedure ActualizarVistaProductos;
    procedure ActualizarVistaVentaActual;
    procedure ActualizarCalculoCambioVista;
    procedure ActualizarVistaHistorial;
    procedure ActualizarVistaCierres;
  public

  end;

var
  frmPrincipal: TfrmPrincipal;

implementation

{$R *.lfm}

{ TfrmPrincipal }

procedure TfrmPrincipal.FormCreate(Sender: TObject);
var
  carpetaEjecutable: String;
begin
  carpetaEjecutable := ExtractFilePath(ParamStr(0));
  FGestor := TGestorCaja.Create(carpetaEjecutable);

  ActualizarVistaProductos;
  ActualizarVistaVentaActual;
  ActualizarVistaHistorial;
  ActualizarVistaCierres;
  FGestor.GenerarResumenJornadaActual(memResumenCierre.Lines);
end;

procedure TfrmPrincipal.btnPromediarClick(Sender: TObject);
var
  mensajeError: String;
begin
  if not FGestor.PromediarProductoVentaActual(lstVentaActual.ItemIndex + 1, mensajeError) then
  begin
    ShowMessage(mensajeError);
    Exit;
  end;
  ActualizarVistaProductos;
  ActualizarVistaVentaActual;
end;

procedure TfrmPrincipal.FormDestroy(Sender: TObject);
begin
  FGestor.Free;
end;

{ ============================================================================
  Metodos privados para refrescar las listas y etiquetas del formulario
  ============================================================================ }

procedure TfrmPrincipal.ActualizarVistaProductos;
var
  i, seleccionAnterior: Integer;
  prod: TProducto;
begin
  seleccionAnterior := cmbProductoVenta.ItemIndex;

  lstProductos.Items.Clear;
  cmbProductoVenta.Items.Clear;

  for i := 1 to FGestor.ObtenerTotalProductos do
  begin
    prod := FGestor.ObtenerProducto(i);
    lstProductos.Items.Add(prod.ObtenerResumenCatalogo);
    cmbProductoVenta.Items.Add(
      prod.ObtenerCodigo + ' - ' + prod.ObtenerNombre + ' (' + MonedaTexto(prod.ObtenerPrecio) + ')'
    );
  end;

  if cmbProductoVenta.Items.Count > 0 then
  begin
    if (seleccionAnterior >= 0) and (seleccionAnterior < cmbProductoVenta.Items.Count) then
      cmbProductoVenta.ItemIndex := seleccionAnterior
    else
      cmbProductoVenta.ItemIndex := 0;
  end;
end;

procedure TfrmPrincipal.ActualizarVistaVentaActual;
var
  ventaAct: TVenta;
  i: Integer;
begin
  ventaAct := FGestor.ObtenerVentaEnPreparacion;
  lstVentaActual.Items.Clear;

  for i := 1 to ventaAct.ObtenerCantidadItems do
    lstVentaActual.Items.Add(ventaAct.ObtenerItem(i).ObtenerLineaDetalle);

  lblTotalVenta.Caption := 'TOTAL: ' + MonedaTexto(ventaAct.ObtenerTotal);
  ActualizarCalculoCambioVista;
end;

procedure TfrmPrincipal.ActualizarCalculoCambioVista;
var
  total, recibido: Double;
  centavosRecibido, centavosTotal: Int64;
begin
  total := FGestor.ObtenerVentaEnPreparacion.ObtenerTotal;

  if rbTransferencia.Checked then
  begin
    edtMontoRecibido.Enabled := False;
    lblCambio.Caption := 'Cambio: No aplica (Transferencia)';
    Exit;
  end;

  edtMontoRecibido.Enabled := True;

  if Trim(edtMontoRecibido.Text) = '' then
  begin
    lblCambio.Caption := 'Cambio: Bs. 0.00';
    Exit;
  end;

  if not TextoAReal(edtMontoRecibido.Text, recibido) then
  begin
    lblCambio.Caption := 'Cambio: Monto invalido';
    Exit;
  end;

  centavosRecibido := Round(recibido * 100.0);
  centavosTotal := Round(total * 100.0);

  if centavosRecibido < centavosTotal then
    lblCambio.Caption := 'Cambio: Faltan ' + MonedaTexto(total - recibido)
  else
    lblCambio.Caption := 'Cambio: ' + MonedaTexto(recibido - total);
end;

procedure TfrmPrincipal.ActualizarVistaHistorial;
var
  i, seleccionAnterior: Integer;
begin
  seleccionAnterior := lstHistorial.ItemIndex;
  lstHistorial.Items.Clear;

  for i := 1 to FGestor.ObtenerTotalVentas do
    lstHistorial.Items.Add(FGestor.ObtenerVenta(i).ObtenerLineaHistorial);

  if lstHistorial.Items.Count > 0 then
  begin
    if (seleccionAnterior >= 0) and (seleccionAnterior < lstHistorial.Items.Count) then
      lstHistorial.ItemIndex := seleccionAnterior
    else
      lstHistorial.ItemIndex := lstHistorial.Items.Count - 1;
    FGestor.GenerarDetalleVenta(lstHistorial.ItemIndex + 1, memDetalleVenta.Lines);
  end
  else
  begin
    memDetalleVenta.Lines.Clear;
    memDetalleVenta.Lines.Add('Aun no existen ventas registradas en el historial.');
  end;
end;

procedure TfrmPrincipal.ActualizarVistaCierres;
var
  i: Integer;
  jornadaTxt: String;
begin
  Str(FGestor.ObtenerJornadaActual, jornadaTxt);
  lblJornadaActual.Caption := 'Jornada abierta actual: #' + jornadaTxt;

  lstCierres.Items.Clear;
  for i := 1 to FGestor.ObtenerTotalCierres do
    lstCierres.Items.Add(FGestor.ObtenerCierre(i).ObtenerLineaResumen);
end;

{ ============================================================================
  1. Eventos de Administracion de Productos
  ============================================================================ }

procedure TfrmPrincipal.btnAgregarProdClick(Sender: TObject);
var
  mensajeError: String;
begin
  if not FGestor.AgregarProducto(edtNombreProd.Text, edtPrecioProd.Text, mensajeError) then
  begin
    ShowMessage(mensajeError);
    Exit;
  end;

  edtNombreProd.Text := '';
  edtPrecioProd.Text := '';
  ActualizarVistaProductos;
  lstProductos.ItemIndex := lstProductos.Items.Count - 1;
  cmbProductoVenta.ItemIndex := cmbProductoVenta.Items.Count - 1;
  ShowMessage('Producto registrado correctamente en el catalogo.');
end;

procedure TfrmPrincipal.btnModificarPrecioClick(Sender: TObject);
var
  indice: Integer;
  prod: TProducto;
  nuevoPrecioTxt, mensajeError: String;
begin
  indice := lstProductos.ItemIndex + 1;
  prod := FGestor.ObtenerProducto(indice);
  if prod = nil then
  begin
    ShowMessage('Seleccione primero un producto en la lista del catalogo.');
    Exit;
  end;

  nuevoPrecioTxt := InputBox(
    'Modificar Precio',
    'Ingrese el nuevo precio (Bs.) para "' + prod.ObtenerNombre + '" (' + prod.ObtenerCodigo + '):',
    RealATexto(prod.ObtenerPrecio)
  );

  if Trim(nuevoPrecioTxt) = '' then
    Exit;

  if not FGestor.ModificarPrecioProducto(indice, nuevoPrecioTxt, mensajeError) then
  begin
    ShowMessage(mensajeError);
    Exit;
  end;

  ActualizarVistaProductos;
  lstProductos.ItemIndex := indice - 1;
  ShowMessage('Precio actualizado correctamente a ' + MonedaTexto(prod.ObtenerPrecio) + '.');
end;

procedure TfrmPrincipal.btnEliminarProdClick(Sender: TObject);
var
  indice: Integer;
  prod: TProducto;
  mensajeError: String;
begin
  indice := lstProductos.ItemIndex + 1;
  prod := FGestor.ObtenerProducto(indice);
  if prod = nil then
  begin
    ShowMessage('Seleccione primero un producto del catalogo para eliminarlo.');
    Exit;
  end;

  if MessageDlg(
    'Confirmar eliminacion del catalogo',
    '¿Desea eliminar permanentemente del catalogo el producto "' +
    prod.ObtenerNombre + '" (' + prod.ObtenerCodigo + ')?' + LineEnding +
    '(Las ventas historicas ya registradas conservaran sus datos).',
    mtConfirmation, [mbYes, mbNo], 0
  ) <> mrYes then
    Exit;

  if not FGestor.EliminarProducto(indice, mensajeError) then
  begin
    ShowMessage(mensajeError);
    Exit;
  end;

  ActualizarVistaProductos;
  ShowMessage('Producto eliminado del catalogo.');
end;

procedure TfrmPrincipal.grpCierreClick(Sender: TObject);
begin

end;

procedure TfrmPrincipal.lstProductosClick(Sender: TObject);
begin
  { Al hacer clic en un producto del catalogo, seleccionarlo tambien para la venta }
  if (lstProductos.ItemIndex >= 0) and (lstProductos.ItemIndex < cmbProductoVenta.Items.Count) then
    cmbProductoVenta.ItemIndex := lstProductos.ItemIndex;
end;

{ ============================================================================
  2 y 3. Eventos de Realizacion de Ventas y Metodos de Pago
  ============================================================================ }

procedure TfrmPrincipal.btnAgregarAVentaClick(Sender: TObject);
var
  indiceProd: Integer;
  mensajeError: String;
begin
  indiceProd := cmbProductoVenta.ItemIndex + 1;
  if not FGestor.AgregarProductoAVentaActual(indiceProd, edtCantidadVenta.Text, mensajeError) then
  begin
    ShowMessage(mensajeError);
    Exit;
  end;

  edtCantidadVenta.Text := '1';
  ActualizarVistaVentaActual;
  lstVentaActual.ItemIndex := lstVentaActual.Items.Count - 1;
end;

procedure TfrmPrincipal.btnQuitarDeVentaClick(Sender: TObject);
var
  indiceItem: Integer;
  mensajeError: String;
begin
  indiceItem := lstVentaActual.ItemIndex + 1;
  if not FGestor.QuitarItemDeVentaActual(indiceItem, mensajeError) then
  begin
    ShowMessage(mensajeError);
    Exit;
  end;

  ActualizarVistaVentaActual;
end;

procedure TfrmPrincipal.btnLimpiarVentaClick(Sender: TObject);
begin
  if FGestor.ObtenerVentaEnPreparacion.ObtenerCantidadItems = 0 then
    Exit;

  if MessageDlg(
    'Vaciar venta en preparacion',
    '¿Desea remover todos los productos de la venta actual sin confirmar?',
    mtConfirmation, [mbYes, mbNo], 0
  ) = mrYes then
  begin
    FGestor.VaciarVentaActual;
    edtMontoRecibido.Text := '';
    ActualizarVistaVentaActual;
  end;
end;

procedure TfrmPrincipal.MetodoPagoClick(Sender: TObject);
begin
  ActualizarCalculoCambioVista;
end;

procedure TfrmPrincipal.edtMontoRecibidoChange(Sender: TObject);
begin
  ActualizarCalculoCambioVista;
end;

procedure TfrmPrincipal.btnConfirmarVentaClick(Sender: TObject);
var
  esEfectivo: Boolean;
  montoTxt, codigoGenerado, mensajeError: String;
  totalActual, cambio: Double;
begin
  if FGestor.ObtenerVentaEnPreparacion.ObtenerCantidadItems = 0 then
  begin
    ShowMessage('Agregue al menos un producto a la venta actual antes de confirmarla.');
    Exit;
  end;

  esEfectivo := rbEfectivo.Checked;
  totalActual := FGestor.ObtenerVentaEnPreparacion.ObtenerTotal;
  montoTxt := Trim(edtMontoRecibido.Text);

  { Si es en efectivo y el campo esta vacio, solicitar cuanto entrega el cliente }
  if esEfectivo and (montoTxt = '') then
  begin
    montoTxt := InputBox(
      'Pago en Efectivo',
      'Total a cobrar: ' + MonedaTexto(totalActual) + LineEnding +
      'Ingrese cuanto dinero entrega el cliente (Bs.):',
      ''
    );
    if Trim(montoTxt) = '' then
      Exit;
    edtMontoRecibido.Text := montoTxt;
  end;

  if not FGestor.ConfirmarVentaActual(esEfectivo, montoTxt, cambio, codigoGenerado, mensajeError) then
  begin
    ShowMessage(mensajeError);
    Exit;
  end;

  edtMontoRecibido.Text := '';
  edtCantidadVenta.Text := '1';
  ActualizarVistaVentaActual;
  ActualizarVistaHistorial;
  FGestor.GenerarResumenJornadaActual(memResumenCierre.Lines);

  if esEfectivo then
    ShowMessage(
      'Venta ' + codigoGenerado + ' registrada con exito.' + LineEnding +
      'Metodo de pago: Efectivo' + LineEnding +
      'Total cobrado : ' + MonedaTexto(totalActual) + LineEnding +
      'Cambio a dar  : ' + MonedaTexto(cambio)
    )
  else
    ShowMessage(
      'Venta ' + codigoGenerado + ' registrada con exito.' + LineEnding +
      'Metodo de pago: Transferencia' + LineEnding +
      'Total cobrado : ' + MonedaTexto(totalActual)
    );
end;

{ ============================================================================
  4 y 5. Eventos de Historial y Anulacion de Ventas
  ============================================================================ }

procedure TfrmPrincipal.lstHistorialClick(Sender: TObject);
var
  indice: Integer;
begin
  indice := lstHistorial.ItemIndex + 1;
  if indice >= 1 then
    FGestor.GenerarDetalleVenta(indice, memDetalleVenta.Lines);
end;

procedure TfrmPrincipal.btnAnularVentaClick(Sender: TObject);
var
  indice: Integer;
  v: TVenta;
  mensajeError: String;
begin
  indice := lstHistorial.ItemIndex + 1;
  v := FGestor.ObtenerVenta(indice);
  if v = nil then
  begin
    ShowMessage('Seleccione primero una venta en la lista del historial.');
    Exit;
  end;

  if not v.EsVigente then
  begin
    ShowMessage('La venta ' + v.ObtenerCodigo + ' ya se encuentra ANULADA.');
    Exit;
  end;

  if v.EstaCerrada then
  begin
    ShowMessage('No se puede anular la venta ' + v.ObtenerCodigo +
      ' porque pertenece a una jornada que ya fue cerrada.');
    Exit;
  end;

  if MessageDlg(
    'Confirmar anulacion de venta',
    '¿Confirma que desea DESHACER / ANULAR la venta ' + v.ObtenerCodigo + '?' + LineEnding +
    'Fecha: ' + v.ObtenerFechaHora + LineEnding +
    'Metodo: ' + v.ObtenerMetodoPago + ' | Importe: ' + MonedaTexto(v.ObtenerTotal) + LineEnding +
    'El registro se conservara como ANULADA y se descontara de los ingresos del dia.',
    mtConfirmation, [mbYes, mbNo], 0
  ) <> mrYes then
    Exit;

  if not FGestor.AnularVentaHistorial(indice, mensajeError) then
  begin
    ShowMessage(mensajeError);
    Exit;
  end;

  ActualizarVistaHistorial;
  FGestor.GenerarResumenJornadaActual(memResumenCierre.Lines);
  ShowMessage('La venta ' + v.ObtenerCodigo + ' fue anulada correctamente. Los totales del dia fueron actualizados.');
end;

{ ============================================================================
  6. Eventos de Cierre de Caja
  ============================================================================ }

procedure TfrmPrincipal.btnResumenActualClick(Sender: TObject);
begin
  lstCierres.ItemIndex := -1;
  FGestor.GenerarResumenJornadaActual(memResumenCierre.Lines);
end;

procedure TfrmPrincipal.btnCerrarJornadaClick(Sender: TObject);
var
  codigoCierre, mensajeError, jornadaTxt: String;
begin
  if FGestor.ContarOperacionesJornadaActual = 0 then
  begin
    ShowMessage(
      'No hay operaciones registradas en la jornada abierta actual.' + LineEnding +
      'Registre al menos una venta antes de realizar el cierre de caja.'
    );
    Exit;
  end;

  Str(FGestor.ObtenerJornadaActual, jornadaTxt);
  if MessageDlg(
    'Confirmar cierre de ventas del dia',
    '¿Desea cerrar la Jornada #' + jornadaTxt + ' y guardar el resumen permanente?' + LineEnding +
    'Al cerrar, se iniciara una nueva jornada conservando todo el historial anterior.',
    mtConfirmation, [mbYes, mbNo], 0
  ) <> mrYes then
    Exit;

  if not FGestor.CerrarJornadaActual(codigoCierre, mensajeError) then
  begin
    ShowMessage(mensajeError);
    Exit;
  end;

  ActualizarVistaHistorial;
  ActualizarVistaCierres;
  lstCierres.ItemIndex := lstCierres.Items.Count - 1;
  FGestor.GenerarDetalleCierreGuardado(FGestor.ObtenerTotalCierres, memResumenCierre.Lines);

  ShowMessage('Cierre de caja ' + codigoCierre + ' guardado exitosamente. Se abrio una nueva jornada.');
end;

procedure TfrmPrincipal.lstCierresClick(Sender: TObject);
var
  indice: Integer;
begin
  indice := lstCierres.ItemIndex + 1;
  if indice >= 1 then
    FGestor.GenerarDetalleCierreGuardado(indice, memResumenCierre.Lines);
end;

end.
