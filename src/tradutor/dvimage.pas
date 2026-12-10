unit dvimage;

interface

uses
  {$IFDEF FPC}
  FPImage;
  {$ELSE}
  Vcl.Graphics;
  {$ENDIF}

type
  TScriptImage = class
  private
    {$IFDEF FPC}
    FBitmap: TFPMemoryImage;
    {$ELSE}
    FBitmap: TBitmap;
    {$ENDIF}
  public
    constructor Create;
    destructor Destroy; override;
    procedure LoadFromFile(const FileName: string);
    procedure DrawFile(X, Y: Integer; const FileName: string);
    procedure SaveToFile(const FileName: string);
  end;

implementation

uses
  SysUtils,
  {$IFDEF FPC}
  FPCanvas, FPImgCanv, FPReadBMP, FPReadJPEG, FPReadPNG,
  FPWriteBMP, FPWriteJPEG, FPWritePNG;
  {$ELSE}
  Vcl.Imaging.jpeg, Vcl.Imaging.pngimage;
  {$ENDIF}

constructor TScriptImage.Create;
begin
  inherited Create;
  {$IFDEF FPC}
  FBitmap := TFPMemoryImage.Create(0, 0);
  {$ELSE}
  FBitmap := TBitmap.Create;
  {$ENDIF}
end;

destructor TScriptImage.Destroy;
begin
  FBitmap.Free;
  inherited Destroy;
end;

procedure TScriptImage.LoadFromFile(const FileName: string);
{$IFNDEF FPC}
var
  Picture: TPicture;
{$ENDIF}
begin
  {$IFDEF FPC}
  FBitmap.LoadFromFile(FileName);
  {$ELSE}
  Picture := TPicture.Create;
  try
    Picture.LoadFromFile(FileName);
    FBitmap.Assign(Picture.Graphic);
  finally
    Picture.Free;
  end;
  {$ENDIF}
end;

procedure TScriptImage.DrawFile(X, Y: Integer; const FileName: string);
var
  {$IFDEF FPC}
  Source: TFPMemoryImage;
  Canvas: TFPImageCanvas;
  {$ELSE}
  Source: TPicture;
  {$ENDIF}
begin
  {$IFDEF FPC}
  Source := TFPMemoryImage.Create(0, 0);
  try
    Source.LoadFromFile(FileName);
    Canvas := TFPImageCanvas.Create(FBitmap);
    try
      Canvas.DrawingMode := dmAlphaBlend;
      Canvas.Draw(X, Y, Source);
    finally
      Canvas.Free;
    end;
  finally
    Source.Free;
  end;
  {$ELSE}
  Source := TPicture.Create;
  try
    Source.LoadFromFile(FileName);
    FBitmap.Canvas.Draw(X, Y, Source.Graphic);
  finally
    Source.Free;
  end;
  {$ENDIF}
end;

procedure TScriptImage.SaveToFile(const FileName: string);
var
  Ext: string;
  {$IFDEF FPC}
  Writer: TFPCustomImageWriter;
  {$ELSE}
  Graphic: TGraphic;
  {$ENDIF}
begin
  Ext := LowerCase(ExtractFileExt(FileName));
  {$IFDEF FPC}
  if Ext = '.png' then
  begin
    Writer := TFPWriterPNG.Create;
    TFPWriterPNG(Writer).UseAlpha := True;
  end
  else if (Ext = '.jpg') or (Ext = '.jpeg') then
    Writer := TFPWriterJPEG.Create
  else
    Writer := TFPWriterBMP.Create;
  try
    FBitmap.SaveToFile(FileName, Writer);
  finally
    Writer.Free;
  end;
  {$ELSE}
  if Ext = '.png' then
    Graphic := TPngImage.Create
  else if (Ext = '.jpg') or (Ext = '.jpeg') then
    Graphic := TJPEGImage.Create
  else
  begin
    FBitmap.SaveToFile(FileName);
    Exit;
  end;
  try
    Graphic.Assign(FBitmap);
    Graphic.SaveToFile(FileName);
  finally
    Graphic.Free;
  end;
  {$ENDIF}
end;

end.
