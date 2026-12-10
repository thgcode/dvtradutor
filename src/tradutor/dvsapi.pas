{------------------------------------------------------------}
{    Rotinas de tratamento de fala SAPI
{    Autor: José Antonio Borges
{    Em 9/10/2000
{------------------------------------------------------------}

unit dvsapi;

interface

uses windows, messages, dvcrt, dvwav, dvsapglb, dvserpro,
{$ifdef WIN64}
     dvsapiremote,
{$else}
     dvsapi4, dvsapi5, dvsapi54,
{$endif}
     sysUtils;

function sapiInic (voz, veloc, tom: integer;
                   tipoSapi: integer; nomeArq: string): boolean;
procedure sapiFim;
procedure sapiFala (s: string);
procedure sapiFalaPchar (p: pchar);
function sapiAtivo (masc: byte): boolean;
    {  masc = 1  - se acabou de processar buffers internos, talvez ainda falando }
    {  masc <> 1 - se audio ou gravação ativa  }
procedure sapiReset;
procedure sapiPegaParam (var param: TParamVoz);
procedure sapiMudaParam (param: TParamVoz);
procedure sapiInfo (nvoz: integer; var paramSapi: TInfoSAPI);
function sapiNumVozes: integer;

function sapiTipo: integer;
{$ifdef WIN64}
function sapiDisponivel: boolean;
{$endif}

implementation

var modeloSapi: integer;

{$ifdef WIN64}
function sapiDisponivel: boolean;
begin
    result := (modeloSapi = 3) or Sapi32Disponivel;
end;
{$endif}

function sapiTipo: integer;
begin
    result := modeloSapi;
end;

function sapiInic (voz, veloc, tom: integer;
                   tipoSapi: integer; nomeArq: string): boolean;
begin
    modeloSapi := tipoSapi;
{$ifdef WIN64}
    if modeloSapi <> 3 then
        Exit(Sapi32Inic(voz, veloc, tom, tipoSapi, nomeArq));
{$endif}
    case modeloSapi of
        3:  result := dvserpro.sapiInic (voz, veloc, tom, nomeArq);
{$ifndef WIN64}
        4:  result := dvsapi4.sapiInic (voz, veloc, tom, nomeArq);
        54: result := dvsapi54.sapiInic (voz, veloc, tom, nomeArq);
    else
            result := dvsapi5.sapiInic (voz, veloc, tom, nomeArq);
{$endif}
    end;
    if result then
        while sapiAtivo(1) do delay (50);
end;

procedure sapiFim;
begin
{$ifdef WIN64}
    if modeloSapi <> 3 then
        Sapi32Fim
    else
{$endif}
    case modeloSapi of
        3: dvserpro.sapiFim;
{$ifndef WIN64}
        4: dvsapi4.sapiFim;
       54: dvsapi54.sapiFim;
    else
           dvsapi5.sapiFim;
{$endif}
    end;
end;

procedure sapiFala (s: string);
begin
{$ifdef WIN64}
    if modeloSapi <> 3 then
        begin
            if (modeloSapi <> 4) or not (keyStopsWave and keypressed) then
                Sapi32Fala(s, False);
        end
    else
{$endif}
    case modeloSapi of
        3: dvserpro.sapiFala (s);
{$ifndef WIN64}
        4: dvsapi4.sapiFala (s);
       54: dvsapi54.sapiFala (s);
    else
           dvsapi5.sapiFala (s);
{$endif}
    end;
end;

procedure sapiFalaPchar (p: pchar);
begin
{$ifdef WIN64}
    if modeloSapi <> 3 then
        begin
            if (modeloSapi <> 4) or not (keyStopsWave and keypressed) then
                Sapi32Fala(StrPas(p), True);
        end
    else
{$endif}
    case modeloSapi of
        3: dvserpro.sapiFalaPchar (p);
{$ifndef WIN64}
        4: dvsapi4.sapiFalaPchar (p);
       54: dvsapi54.sapiFalaPchar (p);
    else
           dvsapi5.sapiFalaPchar (p);
{$endif}
    end;
end;

function sapiAtivo (masc: byte): boolean;
{  masc = 1  - se acabou de processar buffers internos, talvez ainda falando }
{  masc <> 1 - se audio ou gravação ativa  }
begin
    processWindowsQueue;
{$ifdef WIN64}
    if modeloSapi <> 3 then
        begin
            result := Sapi32Ativo(masc);
            if result then PostMessage(crtWindow, WM_USER+1956, 0, 0);
            Exit;
        end;
{$endif}
    case modeloSapi of
        3: result := dvserpro.sapiAtivo (masc);
{$ifndef WIN64}
        4: result := dvsapi4.sapiAtivo (masc);
       54: result := dvsapi54.sapiAtivo (masc);
    else
           result := dvsapi5.sapiAtivo (masc);
{$endif}
    end;
end;

procedure sapiReset;
begin
{$ifdef WIN64}
    if modeloSapi <> 3 then
        Sapi32Reset
    else
{$endif}
    case modeloSapi of
        3: dvserpro.sapiReset;
{$ifndef WIN64}
        4: dvsapi4.sapiReset;
       54: dvsapi54.sapiReset;
    else
           dvsapi5.sapiReset;
{$endif}
    end;
end;

procedure sapiPegaParam (var param: TParamVoz);
begin
{$ifdef WIN64}
    if modeloSapi <> 3 then
        Sapi32PegaParam(param)
    else
{$endif}
    case modeloSapi of
        3: dvserpro.sapiPegaParam (param);
{$ifndef WIN64}
        4: dvsapi4.sapiPegaParam (param);
       54: dvsapi54.sapiPegaParam (param);
    else
           dvsapi5.sapiPegaParam (param);
{$endif}
    end;
    param.tipoSapi := modeloSapi;
end;

procedure sapiMudaParam (param: TParamVoz);
begin
{$ifdef WIN64}
    if modeloSapi <> 3 then
        Sapi32MudaParam(param)
    else
{$endif}
    case modeloSapi of
        3: dvserpro.sapiMudaParam (param);
{$ifndef WIN64}
        4: dvsapi4.sapiMudaParam (param);
       54: dvsapi54.sapiMudaParam (param);
    else
           dvsapi5.sapiMudaParam (param);
{$endif}
    end;
end;

procedure sapiInfo (nvoz: integer; var paramSapi: TInfoSAPI);
begin
{$ifdef WIN64}
    if modeloSapi <> 3 then
        Sapi32Info(nvoz, paramSapi)
    else
{$endif}
    case modeloSapi of
        3: dvserpro.sapiInfo (nvoz, paramSapi);
{$ifndef WIN64}
        4: dvsapi4.sapiInfo (nvoz, paramSapi);
       54: dvsapi54.sapiInfo (nvoz, paramSapi);
    else
           dvsapi5.sapiInfo (nvoz, paramSapi);
{$endif}
    end;
    paramsapi.tipoSapi := modeloSapi;
end;

function sapiNumVozes: integer;
begin
{$ifdef WIN64}
    if modeloSapi <> 3 then Exit(Sapi32NumVozes);
{$endif}
    case modeloSapi of
        3: result := dvserpro.sapiNumVozes;
{$ifndef WIN64}
        4: result := dvsapi4.sapiNumVozes;
       54: result := dvsapi54.sapiNumVozes;
    else
           result := dvsapi5.sapiNumVozes;
{$endif}
    end;
end;

begin
    modeloSapi := 5;
end.
