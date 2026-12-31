with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with GNAT.SHA256;
with Ada.Command_Line; use Ada.Command_Line;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Exceptions;
with Ada.Text_IO;
with GNAT.OS_Lib;
with Terminal_Tools; use Terminal_Tools;

procedure Release_Tool is
   package D renames Ada.Directories;
   package Env renames Ada.Environment_Variables;
   Root : constant String := Repository_Root;
   Resources : constant String := Path (Root, "resources");

   function Setting (Name, Default : String) return String is
      Value : constant String := Env.Value (Name, "");
   begin
      return (if Value = "" then Default else Value);
   end Setting;

   procedure Exec (Name : String; Args : GNAT.OS_Lib.Argument_List) is
      Owned : GNAT.OS_Lib.Argument_List := Args;
      Status : constant Integer := Run (Locate_Executable (Name), Owned);
   begin
      for Item of Owned loop
         GNAT.OS_Lib.Free (Item);
      end loop;
      if Status /= 0 then
         raise Program_Error with Name & " failed";
      end if;
   end Exec;

   procedure Copy (Source, Destination : String; Mode : String := "0644") is
   begin
      Exec ("install", [new String'("-m"), new String'(Mode), new String'("--"),
                        new String'(Source), new String'(Destination)]);
   end Copy;

   procedure Install_Resources (Share, Terminfo : String) is
      Target : constant String := Path (Share, "bracke-terminal/shell-integration");
      procedure Add (Item : D.Directory_Entry_Type) is
      begin
         Copy (D.Full_Name (Item), Target);
      end Add;
   begin
      D.Create_Path (Target);
      D.Create_Path (Terminfo);
      Copy (Path (Root, "bin/terminal_event"), Path (Target, "terminal_event"), "0755");
      D.Search (Path (Resources, "shell-integration"), "bracke-terminal.*",
                [D.Ordinary_File => True, others => False], Add'Access);
      Exec ("tic", [new String'("-x"), new String'("-o"), new String'(Terminfo),
                    new String'(Path (Resources, "terminfo/bracke-terminal.terminfo"))]);
   end Install_Resources;

   procedure Install (Prefix, Binary : String) is
      Share : constant String := Path (Prefix, "share");
   begin
      if not GNAT.OS_Lib.Is_Executable_File (Binary) then
         raise Program_Error with "missing executable " & Binary;
      end if;
      Exec ("install", [new String'("-d"), new String'("--"), new String'(Path (Prefix, "bin")),
                        new String'(Path (Share, "applications")), new String'(Path (Share, "metainfo")),
                        new String'(Path (Share, "bracke-terminal/shell-integration")),
                        new String'(Path (Share, "terminfo"))]);
      Copy (Binary, Path (Prefix, "bin/bracke-terminal"), "0755");
      Copy (Path (Resources, "applications/io.bracke.Terminal.desktop"), Path (Share, "applications"));
      Copy (Path (Resources, "metainfo/io.bracke.Terminal.metainfo.xml"), Path (Share, "metainfo"));
      Install_Resources (Share, Path (Share, "terminfo"));
   end Install;

   procedure Archive (Output : String) is
      Stage : constant String := Create_Work_Directory ("terminal-release");
   begin
      if Stage = "" then
         raise Program_Error with "cannot create staging directory";
      end if;
      Exec ("chmod", [new String'("0700"), new String'("--"), new String'(Stage)]);
      Install (Path (Stage, "usr"), Path (Root, "bin/terminal"));
      Exec ("tar", [new String'("--sort=name"), new String'("--mtime=UTC 2020-01-01"),
                    new String'("--owner=0"), new String'("--group=0"), new String'("--numeric-owner"),
                    new String'("-C"), new String'(Stage), new String'("-czf"), new String'(Output), new String'(".")]);
      Remove_Work_Directory (Stage);
   exception
      when others =>
         Remove_Work_Directory (Stage);
         raise;
   end Archive;

   function SHA256 (Name : String) return String is
      use Ada.Streams;
      package IO renames Ada.Streams.Stream_IO;
      File : IO.File_Type;
      Data : Stream_Element_Array (1 .. 16_384);
      Last : Stream_Element_Offset;
      Hash : GNAT.SHA256.Context := GNAT.SHA256.Initial_Context;
   begin
      IO.Open (File, IO.In_File, Name);
      while not IO.End_Of_File (File) loop
         IO.Read (File, Data, Last);
         GNAT.SHA256.Update (Hash, Data (1 .. Last));
      end loop;
      IO.Close (File);
      return GNAT.SHA256.Digest (Hash);
   end SHA256;

   function Bytes (Name : String) return String is
     (Ada.Strings.Fixed.Trim (D.Size (Name)'Image, Ada.Strings.Both));

   procedure Signature (Name, Key : String; Signing : Boolean) is
   begin
      Exec ("minisign", [new String'((if Signing then "-S" else "-V")),
                         new String'((if Signing then "-s" else "-p")), new String'(Key),
                         new String'("-m"), new String'(Name)]);
   end Signature;

   procedure Sign (Name, Channel, URL : String) is
      use Ada.Text_IO;
      Key : constant String := Setting ("BRACKE_UPDATE_SECRET_KEY", "");
      Version : constant String := Setting ("VERSION", "0.1.0-dev");
      Platform : constant String := Setting ("PLATFORM", "linux-x86_64");
      File : File_Type;
   begin
      if Channel not in "stable" | "beta" | "nightly" or else Key = "" or else URL = "" then
         raise Constraint_Error with "expected stable, beta or nightly, a base URL and BRACKE_UPDATE_SECRET_KEY";
      end if;
      declare
         Manifest : constant String := Path (D.Containing_Directory (D.Full_Name (Name)), Channel & ".update");
         Download : constant String := URL & (if URL (URL'Last) = '/' then "" else "/") & D.Simple_Name (Name);
         Digest : constant String := SHA256 (Name);
         Fields : constant String := Download & Version & Platform;
      begin
         if D.Full_Name (Name) = Manifest or else (for some C of Fields => C < ' ') then
            raise Constraint_Error with "invalid update metadata";
         end if;
         Signature (Name, Key, True);
         Create (File, Out_File, Manifest);
         Put_Line (File, "format=bracke-update-v1");
         Put_Line (File, "channel=" & Channel);
         Put_Line (File, "version=" & Version);
         Put_Line (File, "platform=" & Platform);
         Put_Line (File, "url=" & Download);
         Put_Line (File, "sha256=" & Digest);
         Put_Line (File, "bytes=" & Bytes (Name));
         Close (File);
         Signature (Manifest, Key, True);
      end;
   end Sign;

   procedure Verify (Manifest, Name, Key : String) is
      use Ada.Text_IO;
      File : File_Type;
      Format_OK, Hash_OK, Size_OK : Boolean := False;
      procedure Check (Line, Prefix, Expected : String; Found : in out Boolean) is
      begin
         if Ada.Strings.Fixed.Index (Line, Prefix) = 1 then
            if Found or else Line /= Prefix & Expected then
               raise Constraint_Error with "invalid or duplicate field " & Prefix;
            end if;
            Found := True;
         end if;
      end Check;
   begin
      Signature (Manifest, Key, False);
      Signature (Name, Key, False);
      declare
         Digest : constant String := SHA256 (Name);
      begin
         Open (File, In_File, Manifest);
         while not End_Of_File (File) loop
            declare
               Line : constant String := Get_Line (File);
            begin
               Check (Line, "format=", "bracke-update-v1", Format_OK);
               Check (Line, "sha256=", Digest, Hash_OK);
               Check (Line, "bytes=", Bytes (Name), Size_OK);
            end;
         end loop;
         Close (File);
      end;
      if not (Format_OK and Hash_OK and Size_OK) then
         raise Constraint_Error with "incomplete update manifest";
      end if;
      Put_Line ("Verified " & Name);
   end Verify;

   procedure Feeds (Version, URL, Checksum, Size, Output : String) is
      procedure Render (Name : String) is
         Source : constant String := Read_File (Path (Root, "packaging/" & Name & ".in"));
         Target : constant String := Path (Output, Name);
         File : Ada.Text_IO.File_Type;
         Pos : Positive := Source'First;

         function Matches (Token : String) return Boolean is
           (Pos + Token'Length - 1 <= Source'Last and then Source (Pos .. Pos + Token'Length - 1) = Token);
      begin
         D.Create_Path (D.Containing_Directory (Target));
         Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Target);
         while Pos <= Source'Last loop
            if Matches ("@VERSION@") then
               Ada.Text_IO.Put (File, Version);
               Pos := Pos + 9;
            elsif Matches ("@URL@") then
               Ada.Text_IO.Put (File, URL);
               Pos := Pos + 5;
            elsif Matches ("@SHA256@") then
               Ada.Text_IO.Put (File, Checksum);
               Pos := Pos + 8;
            else
               if Source (Pos) = ASCII.LF then
                  Ada.Text_IO.New_Line (File);
               else
                  Ada.Text_IO.Put (File, Source (Pos));
               end if;
               Pos := Pos + 1;
            end if;
         end loop;
         Ada.Text_IO.Close (File);
      end Render;
      File : Ada.Text_IO.File_Type;
   begin
      if Checksum'Length /= 64 or else (for some C of Checksum => C not in '0' .. '9' | 'a' .. 'f' | 'A' .. 'F')
        or else Size = "" or else (for some C of Size => C not in '0' .. '9')
      then
         raise Constraint_Error with "invalid SHA-256 or archive size";
      end if;
      Render ("homebrew/bracke-terminal.rb");
      Render ("winget/io.bracke.Terminal.installer.yaml");
      Render ("winget/io.bracke.Terminal.yaml");
      Render ("debian/bracke-terminal.sources");
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Path (Output, "archive.size"));
      Ada.Text_IO.Put_Line (File, Size);
      Ada.Text_IO.Close (File);
   end Feeds;
begin
   if Root = "" then
      raise Program_Error with "terminal checkout not found";
   elsif Argument_Count = 1 and then Argument (1) = "install" then
      Install (Setting ("DESTDIR", "") & Setting ("PREFIX", "/usr/local"),
               Setting ("BRACKE_TERMINAL_BINARY", Path (Root, "bin/terminal")));
   elsif Argument_Count = 1 and then Argument (1) = "install-resources" then
      Install_Resources (Setting ("XDG_DATA_HOME", Path (Env.Value ("HOME"), ".local/share")),
                         Setting ("TERMINFO", Path (Env.Value ("HOME"), ".terminfo")));
   elsif Argument_Count in 1 .. 2 and then Argument (1) = "package" then
      Archive (if Argument_Count = 2 then Argument (2)
               else Path (Root, "bracke-terminal-" & Setting ("VERSION", "0.1.0-dev") & "-linux.tar.gz"));
   elsif Argument_Count = 4 and then Argument (1) = "sign" then
      Sign (Argument (2), Argument (3), Argument (4));
   elsif Argument_Count = 4 and then Argument (1) = "verify" then
      Verify (Argument (2), Argument (3), Argument (4));
   elsif Argument_Count = 6 and then Argument (1) = "feeds" then
      Feeds (Argument (2), Argument (3), Argument (4), Argument (5), Argument (6));
   else
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
        "usage: release_tool install | install-resources | package [OUTPUT] | feeds VERSION URL SHA256 SIZE DIR");
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
        "       release_tool sign ARCHIVE CHANNEL URL | verify MANIFEST ARCHIVE PUBLIC_KEY");
      Set_Exit_Status (2);
   end if;
exception
   when E : others =>
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, Ada.Exceptions.Exception_Message (E));
      Set_Exit_Status (Failure);
end Release_Tool;
