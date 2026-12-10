unit dvsapi32owner;

interface

uses Windows;

var
    SapiPipeHandle: THandle;

implementation

uses SysUtils, dvsapipipe;

function WatchOwner(Owner: Pointer): DWORD; stdcall;
begin
    WaitForSingleObject(THandle(PtrUInt(Owner)), INFINITE);
    TerminateProcess(GetCurrentProcess, 0);
    Result := 0;
end;

procedure StartOwnerWatch;
var
    PipeValue, OwnerValue: QWord;
    Owner, Thread: THandle;
    ThreadId: DWORD;
begin
    SetErrorMode(SEM_FAILCRITICALERRORS or SEM_NOGPFAULTERRORBOX);
    if (ParamCount <> 3) or (ParamStr(1) <> SapiPipeArgument) then Halt(0);
    if not TryStrToQWord(ParamStr(2), PipeValue) or (PipeValue > High(PtrUInt)) or
       not TryStrToQWord(ParamStr(3), OwnerValue) or (OwnerValue > High(PtrUInt)) then Halt(1);
    SapiPipeHandle := THandle(PipeValue);
    Owner := THandle(OwnerValue);
    if (GetFileType(SapiPipeHandle) <> FILE_TYPE_PIPE) or
       not SetHandleInformation(SapiPipeHandle, HANDLE_FLAG_INHERIT, 0) or
       not SetHandleInformation(Owner, HANDLE_FLAG_INHERIT, 0) then Halt(1);
    if WaitForSingleObject(Owner, 0) <> WAIT_TIMEOUT then Halt(0);

    { Keep the owner handle and its waiter alive through COM finalization.
      The waiter can terminate the helper even when the SAPI thread is stuck. }
    Thread := CreateThread(nil, 0, @WatchOwner, Pointer(PtrUInt(Owner)), 0, ThreadId);
    if Thread = 0 then Halt(1);
    CloseHandle(Thread);
end;

initialization
    { Start before initializing any of the legacy SAPI/audio units. }
    StartOwnerWatch;

end.
