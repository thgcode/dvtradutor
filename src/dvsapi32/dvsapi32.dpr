program DvSapi32;

{$apptype gui}
{$ifndef CPU386}
  {$fatal Compile este programa com -Pi386 -Twin32}
{$endif}

uses dvsapi32owner, Windows, ActiveX, SysUtils, Classes, dvwav, dvsapi,
     dvsapglb, dvsapipipe;

procedure Serve(Pipe: TSapiPipe);
var
    Request, Reply: TMemoryStream;
    Command: DWORD;
    Active, Success: Boolean;
    Voice, Rate, Pitch, Model: LongInt;
    Text: string;
    Params: TParamVoz;
    Info: TInfoSAPI;
begin
    Request := TMemoryStream.Create;
    Reply := TMemoryStream.Create;
    Active := False;
    try
        while Pipe.ReadPacket(Request, INFINITE) do
        begin
            Command := Request.ReadDWord;
            Reply.Clear;
            Reply.WriteDWord(1);
            Success := True;
            try
                if (Command <> SapiOpen) and not Active then Exit;
                case Command of
                    SapiOpen:
                        begin
                            if Active then Exit;
                            Voice := LongInt(Request.ReadDWord);
                            Rate := LongInt(Request.ReadDWord);
                            Pitch := LongInt(Request.ReadDWord);
                            Model := LongInt(Request.ReadDWord);
                            Text := Request.ReadAnsiString;
                            if Model = 3 then Exit;
                            Active := sapiInic(Voice, Rate, Pitch, Model, Text);
                            Success := Active;
                        end;
                    SapiClose:
                        begin
                            Active := False;
                            sapiFim;
                        end;
                    SapiSpeak:
                        sapiFala(Request.ReadAnsiString);
                    SapiSpeakPChar:
                        begin
                            Text := Request.ReadAnsiString;
                            sapiFalaPChar(PChar(Text));
                        end;
                    SapiBusy:
                        Reply.WriteByte(Ord(sapiAtivo(Request.ReadByte)));
                    SapiStop:
                        sapiReset;
                    SapiGetParams:
                        begin
                            Params := Default(TParamVoz);
                            sapiPegaParam(Params);
                            Reply.WriteBuffer(Params, SizeOf(Params));
                        end;
                    SapiSetParams:
                        begin
                            Request.ReadBuffer(Params, SizeOf(Params));
                            sapiMudaParam(Params);
                        end;
                    SapiVoiceInfo:
                        begin
                            Info := Default(TInfoSAPI);
                            sapiInfo(LongInt(Request.ReadDWord), Info);
                            WriteSapiInfo(Reply, Info);
                        end;
                    SapiVoiceCount:
                        Reply.WriteDWord(sapiNumVozes);
                else
                    Exit;
                end;
            except
                Success := False;
            end;
            if not Success then
            begin
                Reply.Clear;
                Reply.WriteDWord(0);
            end;
            if not Pipe.WritePacket(Reply, INFINITE) then Break;
            if not Success or (Command = SapiClose) then Break;
        end;
    finally
        try
            if Active then sapiFim;
        finally
            Reply.Free;
            Request.Free;
        end;
    end;
end;

procedure Run;
var
    Pipe: TSapiPipe;
begin
    if Failed(CoInitialize(nil)) then Exit;
    try
        { The editor checks its own keyboard before forwarding SAPI 4 speech. }
        keyStopsWave := False;
        Pipe := TSapiPipe.Create(SapiPipeHandle, True);
        try
            Serve(Pipe);
        finally
            Pipe.Free;
        end;
    finally
        CoUninitialize;
    end;
end;

begin
    try
        Run;
    except
        ExitCode := 1;
    end;
end.
