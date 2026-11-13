defmodule Mangalixir.LibraryTest do
  use ExUnit.Case, async: true

  alias Mangalixir.Library

  setup do
    folder =
      Path.join(System.tmp_dir!(), "mangalixir-library-#{System.unique_integer([:positive])}")

    File.mkdir_p!(folder)
    on_exit(fn -> File.rm_rf!(folder) end)

    %{folder: folder}
  end

  describe "check_folder/1" do
    test "takes an existing folder the app can write to", %{folder: folder} do
      assert Library.check_folder(folder) == :ok
    end

    test "rejects relative paths, missing folders, files and read-only folders", %{
      folder: folder
    } do
      file = Path.join(folder, "file.txt")
      File.write!(file, "")
      read_only = Path.join(folder, "read-only")
      File.mkdir_p!(read_only)
      File.chmod!(read_only, 0o555)

      assert {:error, "must be an absolute path"} = Library.check_folder("mangas")
      assert {:error, "must be an existing folder"} = Library.check_folder(Path.join(folder, "x"))
      assert {:error, "must be an existing folder"} = Library.check_folder(file)
      assert {:error, "must be a folder the app can write to"} = Library.check_folder(read_only)
    end
  end

  describe "move/2" do
    setup %{folder: folder} do
      from = Path.join(folder, "from")
      to = Path.join(folder, "to")
      File.mkdir_p!(Path.join(from, "mangas/1"))
      File.write!(Path.join(from, "mangas/1/0001.png"), "page")
      File.mkdir_p!(Path.join(from, "series"))
      File.mkdir_p!(to)

      %{from: from, to: to}
    end

    test "moves the mangas and the series", %{from: from, to: to} do
      assert Library.move(from, to) == :ok

      assert File.read!(Path.join(to, "mangas/1/0001.png")) == "page"
      assert File.dir?(Path.join(to, "series"))
      refute File.exists?(Path.join(from, "mangas"))
      refute File.exists?(Path.join(from, "series"))
    end

    test "moves the manga folders dropped in the library too", %{from: from, to: to} do
      File.mkdir_p!(Path.join(from, "[Mina Fox] Neon Tide"))
      File.write!(Path.join(from, "[Mina Fox] Neon Tide/01.png"), "page")

      assert Library.move(from, to) == :ok
      assert File.read!(Path.join(to, "[Mina Fox] Neon Tide/01.png")) == "page"
    end

    test "takes the place of empty folders", %{from: from, to: to} do
      File.mkdir_p!(Path.join(to, "mangas"))

      assert Library.move(from, to) == :ok
      assert File.read!(Path.join(to, "mangas/1/0001.png")) == "page"
    end

    test "does nothing for the same folder", %{from: from} do
      assert Library.move(from, from <> "/") == :ok
      assert File.exists?(Path.join(from, "mangas/1/0001.png"))
    end

    test "refuses a folder that already holds a library", %{from: from, to: to} do
      File.mkdir_p!(Path.join(to, "series"))
      File.write!(Path.join(to, "series/cover.png"), "")

      assert {:error, "already holds a library"} = Library.move(from, to)
      assert File.exists?(Path.join(from, "mangas/1/0001.png"))
    end
  end

  describe "library folders" do
    test "page_urls/2 encodes each path segment" do
      assert Library.page_urls("[A] B (1)/Ch 1", ["01 #1.png"]) == [
               "/uploads/%5BA%5D%20B%20%281%29/Ch%201/01%20%231.png"
             ]
    end

    test "servable_path?/1 refuses the characters Plug.Static can't serve" do
      assert Library.servable_path?("[A] B (1)/Ch 1")
      refute Library.servable_path?("Re:Zero")
      refute Library.servable_path?("a\\b")
    end
  end
end
