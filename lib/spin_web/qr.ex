defmodule SpinWeb.QR do
  alias QRCode.Render.SvgSettings

  def svg(url) when is_binary(url) do
    settings = %SvgSettings{
      qrcode_color: "#12100e",
      background_color: "#f4ede1",
      scale: 8,
      quiet_zone: 2
    }

    case url |> QRCode.create(:medium) |> QRCode.render(:svg, settings) do
      {:ok, svg} -> svg
      {:error, _reason} -> nil
    end
  end
end
