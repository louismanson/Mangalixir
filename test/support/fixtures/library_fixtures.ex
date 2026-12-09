defmodule Mangalixir.LibraryFixtures do
  @moduledoc """
  A library folder of its own for a test, and images to put in it.
  """

  import ExUnit.Callbacks, only: [on_exit: 1]

  alias Vix.Vips.Image
  alias Vix.Vips.Operation

  @doc """
  Points the library at a new folder, removed after the test, as
  `%{library: folder}`.
  """
  def tmp_library(_context) do
    library =
      Path.join(System.tmp_dir!(), "mangalixir-library-#{System.unique_integer([:positive])}")

    File.mkdir_p!(library)
    default_library_path = Application.fetch_env!(:mangalixir, :library_path)
    Application.put_env(:mangalixir, :library_path, library)

    on_exit(fn ->
      Application.put_env(:mangalixir, :library_path, default_library_path)
      File.rm_rf!(library)
    end)

    %{library: library}
  end

  @doc """
  A black JPEG of `width` by `height` pixels.
  """
  def jpeg!(width, height) do
    {:ok, image} = Operation.black(width, height)
    {:ok, jpeg} = Image.write_to_buffer(image, ".jpg")
    jpeg
  end
end
