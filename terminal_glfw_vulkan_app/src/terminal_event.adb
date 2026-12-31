with Ada.Command_Line; use Ada.Command_Line;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with GNAT.OS_Lib;
with GNAT.Sockets;

procedure Terminal_Event is
   Output : Unbounded_String;
   Hex : constant String := "0123456789ABCDEF";

   procedure OSC (Payload : String) is
   begin
      Append (Output, ASCII.ESC & "]" & Payload & ASCII.ESC & "\");
   end OSC;

   function Encode (Value : String; Path : Boolean := False) return String is
      Result : Unbounded_String;
   begin
      for C of Value loop
         if C in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_' | '.' | '~' | '-' or else (Path and C = '/') then
            Append (Result, C);
         else
            Append (Result, '%' & Hex (1 + Character'Pos (C) / 16) & Hex (1 + Character'Pos (C) mod 16));
         end if;
      end loop;
      return To_String (Result);
   end Encode;

   procedure Finish (Status : String) is
   begin
      if Status'Length not in 1 .. 10 or else (for some C of Status => C not in '0' .. '9') then
         raise Constraint_Error with "invalid exit status";
      end if;
      OSC ("133;D;" & Status);
   end Finish;

   procedure Send (Text : String) is
      First : Positive := Text'First;
      Count : Integer;
   begin
      while First <= Text'Last loop
         Count := GNAT.OS_Lib.Write (GNAT.OS_Lib.Standout, Text (First)'Address, Text'Last - First + 1);
         if Count <= 0 then
            Set_Exit_Status (Failure);
            return;
         end if;
         First := First + Count;
      end loop;
   end Send;
begin
   if Argument_Count = 1 and then Argument (1) = "start" then
      OSC ("133;B");
      OSC ("133;C");
   elsif Argument_Count = 2 and then Argument (1) = "finish" then
      Finish (Argument (2));
   elsif Argument_Count in 2 .. 3 and then Argument (1) = "prompt" then
      if Argument_Count = 3 then
         Finish (Argument (3));
      end if;
      OSC ("7;file://" & Encode (GNAT.Sockets.Host_Name) & Encode (Argument (2), Path => True));
      OSC ("133;A");
   else
      Set_Exit_Status (Failure);
      return;
   end if;
   Send (To_String (Output));
end Terminal_Event;
