unit dvsapipipe;

interface

uses Windows, Classes, dvsapglb;

const
    SapiPipeArgument = '--sapi-pipe-v2';
    SapiPipeBufferSize = 65536;
    SapiMaxPacketSize = 4 * 1024 * 1024;

    SapiOpen = 1;
    SapiClose = 2;
    SapiSpeak = 3;
    SapiSpeakPChar = 4;
    SapiBusy = 5;
    SapiStop = 6;
    SapiGetParams = 7;
    SapiSetParams = 8;
    SapiVoiceInfo = 9;
    SapiVoiceCount = 10;

type
    TSapiPipe = class
    private
        FHandle: THandle;
        FEvent: THandle;
        FPumpMessages: Boolean;
        function Transfer(Buffer: PByte; Count: DWORD; Writing: Boolean;
                          Timeout: DWORD): Boolean;
    public
        constructor Create(Handle: THandle; PumpMessages: Boolean);
        destructor Destroy; override;
        function ReadPacket(Packet: TMemoryStream; Timeout: DWORD): Boolean;
        function WritePacket(Packet: TMemoryStream; Timeout: DWORD): Boolean;
    end;

procedure WriteSapiInfo(Packet: TStream; const Info: TInfoSAPI);
function ReadSapiInfo(Packet: TStream): TInfoSAPI;

implementation

uses SysUtils;

constructor TSapiPipe.Create(Handle: THandle; PumpMessages: Boolean);
begin
    inherited Create;
    FHandle := Handle;
    FPumpMessages := PumpMessages;
    FEvent := CreateEvent(nil, True, False, nil);
    if FEvent = 0 then RaiseLastOSError;
end;

destructor TSapiPipe.Destroy;
begin
    CloseHandle(FHandle);
    if FEvent <> 0 then CloseHandle(FEvent);
    inherited Destroy;
end;

function TSapiPipe.Transfer(Buffer: PByte; Count: DWORD; Writing: Boolean;
                            Timeout: DWORD): Boolean;
var
    Op: TOverlapped;
    Done: DWORD;
    Completed: Boolean;
    Msg: TMsg;
    WaitResult: DWORD;
    Started: QWord;
    Elapsed: QWord;
    Remaining: DWORD;
begin
    Result := False;
    Started := GetTickCount64;
    while Count > 0 do
    begin
        FillChar(Op, SizeOf(Op), 0);
        Op.hEvent := FEvent;
        ResetEvent(FEvent);
        if Writing then
            Completed := WriteFile(FHandle, Buffer^, Count, Done, @Op)
        else
            Completed := ReadFile(FHandle, Buffer^, Count, Done, @Op);

        if not Completed then
        begin
            if GetLastError <> ERROR_IO_PENDING then Exit;
            if FPumpMessages then
            begin
                { The SAPI COM apartment must dispatch messages while the pipe is idle. }
                repeat
                    WaitResult := MsgWaitForMultipleObjects(1, @FEvent, False,
                                                            INFINITE, QS_ALLINPUT);
                    if WaitResult = WAIT_OBJECT_0 + 1 then
                        while PeekMessage(Msg, 0, 0, 0, PM_REMOVE) do
                        begin
                            TranslateMessage(Msg);
                            DispatchMessage(Msg);
                        end;
                until WaitResult <> WAIT_OBJECT_0 + 1;
            end
            else
            begin
                Elapsed := GetTickCount64 - Started;
                Remaining := 0;
                if Elapsed < Timeout then Remaining := Timeout - Elapsed;
                WaitResult := WaitForSingleObject(FEvent, Remaining);
            end;
            if WaitResult <> WAIT_OBJECT_0 then
            begin
                CancelIo(FHandle);
                GetOverlappedResult(FHandle, Op, Done, True);
                Exit;
            end;
            if not GetOverlappedResult(FHandle, Op, Done, False) then Exit;
        end;
        if Done = 0 then Exit;
        Inc(Buffer, Done);
        Dec(Count, Done);
    end;
    Result := True;
end;

function TSapiPipe.ReadPacket(Packet: TMemoryStream; Timeout: DWORD): Boolean;
var
    Size: DWORD;
begin
    Result := False;
    if not Transfer(@Size, SizeOf(Size), False, Timeout) then Exit;
    if Size > SapiMaxPacketSize then Exit;
    Packet.Size := Size;
    Packet.Position := 0;
    Result := Transfer(Packet.Memory, Size, False, Timeout);
end;

function TSapiPipe.WritePacket(Packet: TMemoryStream; Timeout: DWORD): Boolean;
var
    Size: DWORD;
begin
    Result := False;
    if Packet.Size > SapiMaxPacketSize then Exit;
    Size := Packet.Size;
    if not Transfer(@Size, SizeOf(Size), True, Timeout) then Exit;
    Result := Transfer(Packet.Memory, Size, True, Timeout);
end;

procedure WriteSapiInfo(Packet: TStream; const Info: TInfoSAPI);
begin
    Packet.WriteDWord(DWORD(Info.tipoSapi));
    Packet.WriteDWord(DWORD(Info.voz));
    Packet.WriteDWord(DWORD(Info.sexo));
    Packet.WriteDWord(DWORD(Info.idade));
    Packet.WriteDWord(DWORD(Info.lingua));
    Packet.WriteAnsiString(Info.nomeVoz);
    Packet.WriteAnsiString(Info.modo);
    Packet.WriteAnsiString(Info.produtor);
    Packet.WriteAnsiString(Info.produto);
    Packet.WriteAnsiString(Info.estilo);
    Packet.WriteAnsiString(Info.dialeto);
end;

function ReadSapiInfo(Packet: TStream): TInfoSAPI;
begin
    Result.tipoSapi := LongInt(Packet.ReadDWord);
    Result.voz := LongInt(Packet.ReadDWord);
    Result.sexo := LongInt(Packet.ReadDWord);
    Result.idade := LongInt(Packet.ReadDWord);
    Result.lingua := LongInt(Packet.ReadDWord);
    Result.nomeVoz := Packet.ReadAnsiString;
    Result.modo := Packet.ReadAnsiString;
    Result.produtor := Packet.ReadAnsiString;
    Result.produto := Packet.ReadAnsiString;
    Result.estilo := Packet.ReadAnsiString;
    Result.dialeto := Packet.ReadAnsiString;
end;

end.
