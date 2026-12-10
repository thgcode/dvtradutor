unit dvsapiremote;

interface

uses dvsapglb;

function Sapi32Inic(Voice, Rate, Pitch, Model: Integer; const FileName: string): Boolean;
function Sapi32Disponivel: Boolean;
procedure Sapi32Fim;
procedure Sapi32Fala(const Text: string; FromPChar: Boolean);
function Sapi32Ativo(Mask: Byte): Boolean;
procedure Sapi32Reset;
procedure Sapi32PegaParam(var Params: TParamVoz);
procedure Sapi32MudaParam(const Params: TParamVoz);
procedure Sapi32Info(Voice: Integer; var Info: TInfoSAPI);
function Sapi32NumVozes: Integer;

implementation

uses Windows, ActiveX, SysUtils, Classes, dvsapipipe;

const
    HelperName = 'dvsapi32.exe';
    ProcThreadAttributeHandleList = $00020002;
    ExtendedStartupInfoPresent = $00080000;
    FirstPipeInstance = $00080000;
    PipeRejectRemoteClients = $00000008;
    RequestTimeout = 5000;

type
    TStartupInfoExW = record
        StartupInfo: TStartupInfoW;
        Attributes: Pointer;
    end;

function InitializeProcThreadAttributeList(Attributes: Pointer; Count, Flags: DWORD;
                                           var Size: SizeUInt): BOOL;
    stdcall; external 'kernel32.dll';
function UpdateProcThreadAttribute(Attributes: Pointer; Flags: DWORD; Attribute: PtrUInt;
                                   Value: Pointer; Size: SizeUInt;
                                   PreviousValue: Pointer; ReturnSize: Pointer): BOOL;
    stdcall; external 'kernel32.dll';
procedure DeleteProcThreadAttributeList(Attributes: Pointer);
    stdcall; external 'kernel32.dll';

var
    Worker: THandle;
    Pipe: TSapiPipe;

procedure CloseHelper(Graceful: Boolean);
var
    Timeout: DWORD;
begin
    FreeAndNil(Pipe);
    if Worker = 0 then Exit;
    Timeout := 0;
    if Graceful then Timeout := 500;
    if WaitForSingleObject(Worker, Timeout) <> WAIT_OBJECT_0 then
    begin
        TerminateProcess(Worker, 1);
        WaitForSingleObject(Worker, 500);
    end;
    CloseHandle(Worker);
    Worker := 0;
end;

function OpenHelper: Boolean;
var
    PipeId: TGUID;
    PipeName, ExeName, CommandLine: UnicodeString;
    ModuleName: array[0..32767] of WideChar;
    ModuleLength: DWORD;
    ServerPipe, OwnedPipe: THandle;
    InheritedHandles: record
        Pipe, Owner: THandle;
    end;
    Security: TSecurityAttributes;
    ConnectOp: TOverlapped;
    Startup: TStartupInfoExW;
    Child: TProcessInformation;
    AttributeBytes: SizeUInt;
begin
    Result := False;
    ModuleLength := GetModuleFileNameW(0, @ModuleName[0], Length(ModuleName));
    if (ModuleLength = 0) or (ModuleLength >= Length(ModuleName)) then Exit;
    SetString(ExeName, PWideChar(@ModuleName[0]), ModuleLength);
    ExeName := ExtractFilePath(ExeName) + HelperName;
    if CoCreateGuid(PipeId) <> S_OK then Exit;
    PipeName := '\\.\pipe\dvtradutor-sapi-' + UnicodeString(GUIDToString(PipeId));

    ServerPipe := CreateNamedPipeW(PWideChar(PipeName),
        PIPE_ACCESS_DUPLEX or FILE_FLAG_OVERLAPPED or FirstPipeInstance,
        PIPE_TYPE_BYTE or PIPE_READMODE_BYTE or PIPE_WAIT or PipeRejectRemoteClients,
        1, SapiPipeBufferSize, SapiPipeBufferSize, 0, nil);
    if ServerPipe = INVALID_HANDLE_VALUE then Exit;
    InheritedHandles.Pipe := INVALID_HANDLE_VALUE;
    InheritedHandles.Owner := 0;
    try
        Security := Default(TSecurityAttributes);
        Security.nLength := SizeOf(Security);
        Security.bInheritHandle := True;
        InheritedHandles.Pipe := CreateFileW(PWideChar(PipeName), GENERIC_READ or GENERIC_WRITE,
            0, @Security, OPEN_EXISTING, FILE_FLAG_OVERLAPPED, 0);
        if InheritedHandles.Pipe = INVALID_HANDLE_VALUE then Exit;
        ConnectOp := Default(TOverlapped);
        if not ConnectNamedPipe(ServerPipe, @ConnectOp) and
           (GetLastError <> ERROR_PIPE_CONNECTED) then Exit;

        { Pass a real handle to this process. It stays valid after exit and
          signals even if the editor is terminated during CreateProcessW. }
        if not DuplicateHandle(GetCurrentProcess, GetCurrentProcess, GetCurrentProcess,
                               @InheritedHandles.Owner, SYNCHRONIZE, True, 0) then Exit;

        Startup := Default(TStartupInfoExW);
        Startup.StartupInfo.cb := SizeOf(Startup);
        Startup.StartupInfo.dwFlags := STARTF_USESHOWWINDOW;
        Startup.StartupInfo.wShowWindow := SW_HIDE;
        AttributeBytes := 0;
        InitializeProcThreadAttributeList(nil, 1, 0, AttributeBytes);
        if AttributeBytes = 0 then Exit;
        GetMem(Startup.Attributes, AttributeBytes);
        try
            if not InitializeProcThreadAttributeList(Startup.Attributes, 1, 0,
                                                     AttributeBytes) then Exit;
            try
                if not UpdateProcThreadAttribute(Startup.Attributes, 0,
                    ProcThreadAttributeHandleList, @InheritedHandles,
                    SizeOf(InheritedHandles), nil, nil) then Exit;
                CommandLine := '"' + ExeName + '" ' + SapiPipeArgument + ' ' +
                               UnicodeString(UIntToStr(PtrUInt(InheritedHandles.Pipe))) + ' ' +
                               UnicodeString(UIntToStr(PtrUInt(InheritedHandles.Owner)));
                UniqueString(CommandLine);
                if not CreateProcessW(PWideChar(ExeName), PWideChar(CommandLine),
                    nil, nil, True, ExtendedStartupInfoPresent or CREATE_NO_WINDOW,
                    nil, nil, Startup.StartupInfo, Child) then Exit;
                Worker := Child.hProcess;
                CloseHandle(Child.hThread);
            finally
                DeleteProcThreadAttributeList(Startup.Attributes);
            end;
        finally
            FreeMem(Startup.Attributes);
        end;

        OwnedPipe := ServerPipe;
        ServerPipe := INVALID_HANDLE_VALUE;
        Pipe := TSapiPipe.Create(OwnedPipe, False);
        Result := True;
    finally
        if InheritedHandles.Owner <> 0 then CloseHandle(InheritedHandles.Owner);
        if InheritedHandles.Pipe <> INVALID_HANDLE_VALUE then CloseHandle(InheritedHandles.Pipe);
        if ServerPipe <> INVALID_HANDLE_VALUE then CloseHandle(ServerPipe);
        if not Result then CloseHelper(False);
    end;
end;

function CallHelper(Packet: TMemoryStream): Boolean;
begin
    Result := False;
    if Pipe = nil then Exit;
    if (Packet.Size <= SapiMaxPacketSize) and
       Pipe.WritePacket(Packet, RequestTimeout) and
       Pipe.ReadPacket(Packet, RequestTimeout) and
       (Packet.Size >= SizeOf(DWORD)) and (Packet.ReadDWord = 1) then
        Result := True
    else
        CloseHelper(False);
end;

function NewRequest(Command: DWORD): TMemoryStream;
begin
    Result := TMemoryStream.Create;
    Result.WriteDWord(Command);
end;

function SimpleRequest(Command: DWORD): Boolean;
var
    Packet: TMemoryStream;
begin
    Packet := NewRequest(Command);
    try
        Result := CallHelper(Packet);
    finally
        Packet.Free;
    end;
end;

function Sapi32Inic(Voice, Rate, Pitch, Model: Integer; const FileName: string): Boolean;
var
    Packet: TMemoryStream;
begin
    Sapi32Fim;
    Result := False;
    if not OpenHelper then Exit;
    Packet := NewRequest(SapiOpen);
    try
        Packet.WriteDWord(DWORD(Voice));
        Packet.WriteDWord(DWORD(Rate));
        Packet.WriteDWord(DWORD(Pitch));
        Packet.WriteDWord(DWORD(Model));
        Packet.WriteAnsiString(FileName);
        Result := CallHelper(Packet);
    finally
        Packet.Free;
    end;
end;

function Sapi32Disponivel: Boolean;
begin
    Result := Pipe <> nil;
end;

procedure Sapi32Fim;
begin
    if Pipe <> nil then
        CloseHelper(SimpleRequest(SapiClose));
end;

procedure Sapi32Fala(const Text: string; FromPChar: Boolean);
var
    Packet: TMemoryStream;
begin
    if FromPChar then
        Packet := NewRequest(SapiSpeakPChar)
    else
        Packet := NewRequest(SapiSpeak);
    try
        Packet.WriteAnsiString(Text);
        CallHelper(Packet);
    finally
        Packet.Free;
    end;
end;

function Sapi32Ativo(Mask: Byte): Boolean;
var
    Packet: TMemoryStream;
begin
    Packet := NewRequest(SapiBusy);
    try
        Packet.WriteByte(Mask);
        Result := CallHelper(Packet) and (Packet.ReadByte <> 0);
    finally
        Packet.Free;
    end;
end;

procedure Sapi32Reset;
begin
    SimpleRequest(SapiStop);
end;

procedure Sapi32PegaParam(var Params: TParamVoz);
var
    Packet: TMemoryStream;
begin
    Packet := NewRequest(SapiGetParams);
    try
        if CallHelper(Packet) then Packet.ReadBuffer(Params, SizeOf(Params));
    finally
        Packet.Free;
    end;
end;

procedure Sapi32MudaParam(const Params: TParamVoz);
var
    Packet: TMemoryStream;
begin
    Packet := NewRequest(SapiSetParams);
    try
        Packet.WriteBuffer(Params, SizeOf(Params));
        CallHelper(Packet);
    finally
        Packet.Free;
    end;
end;

procedure Sapi32Info(Voice: Integer; var Info: TInfoSAPI);
var
    Packet: TMemoryStream;
begin
    Packet := NewRequest(SapiVoiceInfo);
    try
        Packet.WriteDWord(DWORD(Voice));
        if CallHelper(Packet) then Info := ReadSapiInfo(Packet);
    finally
        Packet.Free;
    end;
end;

function Sapi32NumVozes: Integer;
var
    Packet: TMemoryStream;
begin
    Result := 0;
    Packet := NewRequest(SapiVoiceCount);
    try
        if CallHelper(Packet) then Result := Packet.ReadDWord;
    finally
        Packet.Free;
    end;
end;

finalization
    CloseHelper(False);
end.
