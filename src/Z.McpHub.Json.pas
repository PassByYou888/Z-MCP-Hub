{ Z-MCP Hub - tiny JSON reader/writer used by the hub core and MCP stdio server }

unit Z.McpHub.Json;

{$DEFINE FPC_DELPHI_MODE}
{$I ..\dep\Z.Define.inc}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes;

type
  TJKind = (jkNull, jkBool, jkNumber, jkString, jkArray, jkObject);

  TJValue = class
  public
    Kind: TJKind;
    BoolV: Boolean;
    NumV: Double;
    StrV: string;
    Arr: TList;        { TJValue list: array items / object values }
    Keys: TStringList; { object keys; index matches Arr index }
    constructor Create(AKind: TJKind);
    destructor Destroy; override;
    function FindKey(const key: string): Integer;
    function Prop(const key: string): TJValue;
    function Has(const key: string): Boolean;
    function GetStr(const key, def: string): string;
    function GetInt(const key: string; def: Integer): Integer;
    function GetBool(const key: string; def: Boolean): Boolean;
    function GetDouble(const key: string; def: Double): Double;
    function Clone: TJValue;
    procedure SetProp(const key: string; v: TJValue);
  end;

function NewJObject: TJValue;
function NewJArray: TJValue;
function NewJStr(const s: string): TJValue;
function NewJInt(n: Int64): TJValue;
function NewJBool(b: Boolean): TJValue;
function NewJNull: TJValue;
function ParseJSON(const s: string; out v: TJValue; out err: string): Boolean;
function SerializeJSON(v: TJValue): string;
function JsonEscape(const s: string): string;
function JsonQuote(const s: string): string;
function JsonIDText(v: TJValue): string;

implementation

uses
  Math;

function ParseBoolLoose(const s: string; def: Boolean): Boolean;
var
  t: string;
begin
  t := LowerCase(Trim(s));
  if (t = '1') or (t = 'true') or (t = 'yes') or (t = 'on') then Result := True
  else if (t = '0') or (t = 'false') or (t = 'no') or (t = 'off') then Result := False
  else Result := def;
end;

constructor TJValue.Create(AKind: TJKind);
begin
  inherited Create;
  Kind := AKind;
  Arr := TList.Create;
  Keys := TStringList.Create;
end;

destructor TJValue.Destroy;
var
  i: Integer;
begin
  if Arr <> nil then
    for i := 0 to Arr.Count - 1 do
      TJValue(Arr[i]).Free;
  Arr.Free;
  Keys.Free;
  inherited Destroy;
end;

function ASCIIKeyEqual(const a, b: string): Boolean;
var
  i: Integer;
  ca, cb: Char;
begin
  Result := False;
  if Length(a) <> Length(b) then exit;
  for i := 1 to Length(a) do
    begin
      ca := a[i];
      cb := b[i];
      if (ca >= 'A') and (ca <= 'Z') then ca := Chr(Ord(ca) + 32);
      if (cb >= 'A') and (cb <= 'Z') then cb := Chr(Ord(cb) + 32);
      if ca <> cb then exit;
    end;
  Result := True;
end;

function TJValue.FindKey(const key: string): Integer;
var
  i: Integer;
begin
  for i := 0 to Keys.Count - 1 do
    if ASCIIKeyEqual(Keys[i], key) then exit(i);
  Result := -1;
end;

function TJValue.Prop(const key: string): TJValue;
var
  i: Integer;
begin
  Result := nil;
  if Kind <> jkObject then exit;
  i := FindKey(key);
  if (i >= 0) and (i < Arr.Count) then
    Result := TJValue(Arr[i]);
end;

function TJValue.Has(const key: string): Boolean;
begin
  Result := Prop(key) <> nil;
end;

procedure TJValue.SetProp(const key: string; v: TJValue);
var
  i: Integer;
begin
  if Kind <> jkObject then exit;
  i := FindKey(key);
  if i >= 0 then
    begin
      if i < Arr.Count then
        TJValue(Arr[i]).Free;
      Arr[i] := v;
    end
  else
    begin
      Keys.Add(key);
      Arr.Add(v);
    end;
end;

function TJValue.GetStr(const key, def: string): string;
var
  v: TJValue;
begin
  v := Prop(key);
  if (v = nil) or (v.Kind = jkNull) then
    Result := def
  else if v.Kind = jkString then
    Result := v.StrV
  else if v.Kind = jkNumber then
    Result := FloatToStr(v.NumV)
  else if v.Kind = jkBool then
    begin
      if v.BoolV then Result := 'true' else Result := 'false';
    end
  else
    Result := def;
end;

function TJValue.GetInt(const key: string; def: Integer): Integer;
var
  v: TJValue;
begin
  v := Prop(key);
  if (v = nil) or (v.Kind = jkNull) then
    Result := def
  else if v.Kind = jkNumber then
    Result := Round(v.NumV)
  else if v.Kind = jkString then
    Result := StrToIntDef(Trim(v.StrV), def)
  else
    Result := def;
end;

function TJValue.GetBool(const key: string; def: Boolean): Boolean;
var
  v: TJValue;
begin
  v := Prop(key);
  if (v = nil) or (v.Kind = jkNull) then
    Result := def
  else if v.Kind = jkBool then
    Result := v.BoolV
  else if v.Kind = jkNumber then
    Result := v.NumV <> 0
  else if v.Kind = jkString then
    Result := ParseBoolLoose(v.StrV, def)
  else
    Result := def;
end;

function TJValue.GetDouble(const key: string; def: Double): Double;
var
  v: TJValue;
begin
  v := Prop(key);
  if (v <> nil) and (v.Kind = jkNumber) then
    Result := v.NumV
  else
    Result := def;
end;

function TJValue.Clone: TJValue;
var
  i: Integer;
begin
  Result := TJValue.Create(Kind);
  Result.BoolV := BoolV;
  Result.NumV := NumV;
  Result.StrV := StrV;
  for i := 0 to Arr.Count - 1 do
    begin
      Result.Keys.Add(Keys[i]);
      Result.Arr.Add(TJValue(Arr[i]).Clone);
    end;
end;

function NewJObject: TJValue;
begin
  Result := TJValue.Create(jkObject);
end;

function NewJArray: TJValue;
begin
  Result := TJValue.Create(jkArray);
end;

function NewJStr(const s: string): TJValue;
begin
  Result := TJValue.Create(jkString);
  Result.StrV := s;
end;

function NewJInt(n: Int64): TJValue;
begin
  Result := TJValue.Create(jkNumber);
  Result.NumV := n;
end;

function NewJBool(b: Boolean): TJValue;
begin
  Result := TJValue.Create(jkBool);
  Result.BoolV := b;
end;

function NewJNull: TJValue;
begin
  Result := TJValue.Create(jkNull);
end;

type
  TJParser = class
  public
    S: string;
    P: Integer;
    Err: string;
    constructor Create(const AS_: string);
    procedure SkipWS;
    function ParseValue: TJValue;
    function ParseString: string;
    function ParseNumber: TJValue;
    function ParseArray: TJValue;
    function ParseObject: TJValue;
  end;

constructor TJParser.Create(const AS_: string);
begin
  inherited Create;
  S := AS_;
  P := 1;
  Err := '';
end;

procedure TJParser.SkipWS;
begin
  while (P <= Length(S)) and (S[P] in [' ', #9, #10, #13]) do
    Inc(P);
  { tolerate UTF-8 BOM }
  if (P = 1) and (Length(S) >= 1) and (S[1] = #$EF) then
    begin
      if (Length(S) >= 3) and (S[2] = #$BB) and (S[3] = #$BF) then
        Inc(P, 3);
    end;
end;

function TJParser.ParseString: string;
var
  c: Char;
  code: Integer;
begin
  Result := '';
  if (P > Length(S)) or (S[P] <> '"') then
    begin
      Err := 'expected string';
      exit;
    end;
  Inc(P);
  while P <= Length(S) do
    begin
      c := S[P];
      Inc(P);
      if c = '"' then exit;
      if c = '\' then
        begin
          if P > Length(S) then break;
          c := S[P];
          Inc(P);
          case c of
            '"', '\', '/': Result := Result + c;
            'b': Result := Result + #8;
            'f': Result := Result + #12;
            'n': Result := Result + #10;
            'r': Result := Result + #13;
            't': Result := Result + #9;
            'u':
              begin
                if P + 3 <= Length(S) then
                  begin
                    code := StrToIntDef('$' + Copy(S, P, 4), 0);
                    Inc(P, 4);
                    if code > 0 then
                      Result := Result + UTF8Encode(WideChar(code));
                  end;
              end;
          else
            Result := Result + c;
          end;
        end
      else
        Result := Result + c;
    end;
end;

function TJParser.ParseNumber: TJValue;
var
  start: Integer;
  t: string;
  v: Double;
begin
  start := P;
  while (P <= Length(S)) and (S[P] in ['0' .. '9', '-', '+', '.', 'e', 'E']) do
    Inc(P);
  t := Copy(S, start, P - start);
  if TryStrToFloat(t, v) then
    begin
      Result := TJValue.Create(jkNumber);
      Result.NumV := v;
    end
  else
    begin
      Err := 'bad number: ' + t;
      Result := nil;
    end;
end;

function TJParser.ParseArray: TJValue;
var
  item: TJValue;
begin
  Result := TJValue.Create(jkArray);
  Inc(P); { [ }
  SkipWS;
  if (P <= Length(S)) and (S[P] = ']') then
    begin
      Inc(P);
      exit;
    end;
  while P <= Length(S) do
    begin
      SkipWS;
      item := ParseValue;
      if item = nil then exit;
      Result.Arr.Add(item);
      SkipWS;
      if (P <= Length(S)) and (S[P] = ',') then
        begin
          Inc(P);
          continue;
        end;
      if (P <= Length(S)) and (S[P] = ']') then
        begin
          Inc(P);
          exit;
        end;
      Err := 'expected , or ] in array';
      exit;
    end;
end;

function TJParser.ParseObject: TJValue;
var
  key: string;
  item: TJValue;
begin
  Result := TJValue.Create(jkObject);
  Inc(P); { skip open brace }
  SkipWS;
  if (P <= Length(S)) and (S[P] = '}') then
    begin
      Inc(P);
      exit;
    end;
  while P <= Length(S) do
    begin
      SkipWS;
      key := ParseString;
      if Err <> '' then exit;
      SkipWS;
      if (P > Length(S)) or (S[P] <> ':') then
        begin
          Err := 'expected : in object';
          exit;
        end;
      Inc(P);
      SkipWS;
      item := ParseValue;
      if item = nil then exit;
      Result.Keys.Add(key);
      Result.Arr.Add(item);
      SkipWS;
      if (P <= Length(S)) and (S[P] = ',') then
        begin
          Inc(P);
          continue;
        end;
      if (P <= Length(S)) and (S[P] = '}') then
        begin
          Inc(P);
          exit;
        end;
      Err := 'expected , or } in object';
      exit;
    end;
end;

function TJParser.ParseValue: TJValue;
var
  t: string;
begin
  Result := nil;
  SkipWS;
  if P > Length(S) then
    begin
      Err := 'unexpected end of input';
      exit;
    end;
  case S[P] of
    '{': Result := ParseObject;
    '[': Result := ParseArray;
    '"':
      begin
        t := ParseString;
        if Err <> '' then exit;
        Result := TJValue.Create(jkString);
        Result.StrV := t;
      end;
    't':
      begin
        if Copy(S, P, 4) = 'true' then
          begin
            Inc(P, 4);
            Result := TJValue.Create(jkBool);
            Result.BoolV := True;
          end
        else
          Err := 'bad literal';
      end;
    'f':
      begin
        if Copy(S, P, 5) = 'false' then
          begin
            Inc(P, 5);
            Result := TJValue.Create(jkBool);
            Result.BoolV := False;
          end
        else
          Err := 'bad literal';
      end;
    'n':
      begin
        if Copy(S, P, 4) = 'null' then
          begin
            Inc(P, 4);
            Result := TJValue.Create(jkNull);
          end
        else
          Err := 'bad literal';
      end;
  else
    if S[P] in ['0' .. '9', '-'] then
      Result := ParseNumber
    else
      Err := 'unexpected character: ' + S[P];
  end;
end;

function ParseJSON(const s: string; out v: TJValue; out err: string): Boolean;
var
  parser: TJParser;
begin
  v := nil;
  err := '';
  parser := TJParser.Create(s);
  try
    v := parser.ParseValue;
    err := parser.Err;
    Result := (err = '') and (v <> nil);
    if not Result then
      begin
        v.Free;
        v := nil;
      end;
  finally
    parser.Free;
  end;
end;

function JsonEscape(const s: string): string;
var
  i, n, k: Integer;
  c: AnsiChar;
  buf, esc: string;
begin
  SetLength(buf, Length(s) * 6 + 4);
  n := 0;
  for i := 1 to Length(s) do
    begin
      c := s[i];
      esc := '';
      case c of
        '"': esc := '\"';
        '\': esc := '\\';
        #8: esc := '\b';
        #9: esc := '\t';
        #10: esc := '\n';
        #12: esc := '\f';
        #13: esc := '\r';
      else
        if Ord(c) < 32 then esc := '\u' + IntToHex(Ord(c), 4)
        else esc := c;
      end;
      for k := 1 to Length(esc) do
        begin
          Inc(n);
          buf[n] := esc[k];
        end;
    end;
  SetLength(buf, n);
  Result := buf;
end;

function JsonQuote(const s: string): string;
begin
  Result := '"' + JsonEscape(s) + '"';
end;

function NumToJsonText(d: Double): string;
var
  r: Int64;
  t: string;
begin
  if (Abs(d) < 1e15) and (Abs(d - Round(d)) < 1e-9) then
    begin
      r := Round(d);
      Result := IntToStr(r);
    end
  else
    begin
      t := FloatToStr(d);
      Result := StringReplace(t, ',', '.', [rfReplaceAll]);
    end;
end;

function SerializeJSON(v: TJValue): string;
var
  i: Integer;
begin
  if v = nil then exit('null');
  case v.Kind of
    jkNull: Result := 'null';
    jkBool: if v.BoolV then Result := 'true' else Result := 'false';
    jkNumber: Result := NumToJsonText(v.NumV);
    jkString: Result := JsonQuote(v.StrV);
    jkArray:
      begin
        Result := '[';
        for i := 0 to v.Arr.Count - 1 do
          begin
            if i > 0 then Result := Result + ',';
            Result := Result + SerializeJSON(TJValue(v.Arr[i]));
          end;
        Result := Result + ']';
      end;
    jkObject:
      begin
        Result := '{';
        for i := 0 to v.Arr.Count - 1 do
          begin
            if i > 0 then Result := Result + ',';
            Result := Result + JsonQuote(v.Keys[i]) + ':' + SerializeJSON(TJValue(v.Arr[i]));
          end;
        Result := Result + '}';
      end;
  else
    Result := 'null';
  end;
end;

function JsonIDText(v: TJValue): string;
begin
  if v = nil then
    Result := 'null'
  else if v.Kind = jkString then
    Result := JsonQuote(v.StrV)
  else if v.Kind = jkNumber then
    Result := NumToJsonText(v.NumV)
  else
    Result := 'null';
end;

end.