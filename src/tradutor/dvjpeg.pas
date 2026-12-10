{ Reescrita da unit dvjpeg para funcionar com Free Pascal }
{ Autor: Thiago Seus
{ Em 13/03/2026 }

unit dvjpeg;

interface

procedure CopyJpegToBmp(const FJpegFile, FBmpFile: string);

implementation

uses
  {$IFDEF FPC}
  Classes, SysUtils, FPImage, FPReadJPEG, FPWriteBMP;
  {$ELSE}
  Vcl.Graphics, Vcl.Imaging.jpeg;
  {$ENDIF}

procedure CopyJpegToBmp(const FJpegFile, FBmpFile: string);
{$IFDEF FPC}
var
  Reader: TFPReaderJPEG;
  Writer: TFPWriterBMP;
  Img: TFPMemoryImage;
  FSIn, FSOut: TFileStream;
begin
  // Ensure output file does not exist
  if FileExists(FBmpFile) then
    DeleteFile(FBmpFile);

  FSIn := TFileStream.Create(FJpegFile, fmOpenRead or fmShareDenyWrite);
  FSOut := TFileStream.Create(FBmpFile, fmCreate);
  Reader := TFPReaderJPEG.Create;
  Writer := TFPWriterBMP.Create;
  Img := TFPMemoryImage.Create(0, 0);

  try
    // Load JPEG into memory image
    Img.LoadFromStream(FSIn, Reader);

    // Save as BMP
    Img.SaveToStream(FSOut, Writer);
  finally
    Img.Free;
    Reader.Free;
    Writer.Free;
    FSIn.Free;
    FSOut.Free;
  end;
end;
{$ELSE}
var
  Jpeg: TJPEGImage;
  Bitmap: TBitmap;
begin
  Jpeg := TJPEGImage.Create;
  try
    Jpeg.LoadFromFile(FJpegFile);
    Bitmap := TBitmap.Create;
    try
      Bitmap.Assign(Jpeg);
      Bitmap.SaveToFile(FBmpFile);
    finally
      Bitmap.Free;
    end;
  finally
    Jpeg.Free;
  end;
end;
{$ENDIF}

end.
