defmodule SpinWeb.EventLinks do
  def join_url(socket, code) do
    absolute_url(socket, "/w/#{code}")
  end

  def screen_url(socket, code) do
    absolute_url(socket, "/w/#{code}/screen")
  end

  def overlay_url(socket, code) do
    absolute_url(socket, "/w/#{code}/screen?overlay=1")
  end

  defp absolute_url(socket, path) do
    case socket.host_uri do
      %URI{} = uri -> URI.to_string(%{uri | path: path, query: nil, fragment: nil})
      _other -> SpinWeb.Endpoint.url() <> path
    end
  end
end
