defmodule SpinWeb.Layouts do
  use SpinWeb, :html

  embed_templates "layouts/*"

  attr :flash, :map, required: true
  attr :current_scope, :map, default: nil
  attr :inner_content, :any, default: nil
  slot :inner_block

  def app(assigns) do
    ~H"""
    <header class="site-header">
      <div class="site-header-inner">
        <.link href={~p"/"} class="brand">
          <img src={~p"/images/logo.svg"} alt="" />
          <span>spin</span>
        </.link>

        <nav class="site-nav">
          <a class="nav-link nav-how" href={~p"/#how"}>How it works</a>

          <%= if @current_scope do %>
            <.link href={~p"/events"} class="nav-link">Events</.link>
            <.link href={~p"/events#new"} class="btn btn-primary btn-sm hidden sm:inline-flex">
              New event
            </.link>
            <details class="account-menu">
              <summary class="nav-user cursor-pointer list-none">
                <span class="nav-avatar">{avatar_letter(@current_scope.user.username)}</span>
                <span>{@current_scope.user.username}</span>
              </summary>
              <div class="account-menu-panel">
                <.link href={~p"/events"}>Your events</.link>
                <.link href={~p"/users/settings"}>Account settings</.link>
                <.link href={~p"/users/log-out"} method="delete" class="text-error">
                  Log out
                </.link>
              </div>
            </details>
          <% else %>
            <.link href={~p"/users/log-in"} class="nav-link">Log in</.link>
            <.link href={~p"/users/register"} class="btn btn-primary btn-sm">Create account</.link>
          <% end %>
        </nav>
      </div>
    </header>

    <main class="app-main">
      <%= if @inner_content do %>
        {@inner_content}
      <% else %>
        {render_slot(@inner_block)}
      <% end %>
    </main>

    <footer class="site-footer">
      <span>spin · open-source live prize wheel</span>
      <a
        class="hover:opacity-100"
        href="https://github.com/Sqrilizz/spin"
        rel="noreferrer"
        target="_blank"
      >
        GitHub
      </a>
      <span>MIT licensed</span>
      <span class="credit">by sqrilizz</span>
    </footer>

    <.flash_group flash={@flash} />
    """
  end

  defp avatar_letter(username) when is_binary(username) and username != "" do
    username |> String.first() |> String.upcase()
  end

  defp avatar_letter(_username), do: "?"

  attr :flash, :map, required: true

  def flash_group(assigns) do
    ~H"""
    <div id="flash-group" aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />

      <.flash
        id="client-error"
        kind={:error}
        title="Connection lost"
        phx-disconnected={
          show(".phx-client-error #client-error")
          |> JS.remove_attribute("hidden", to: ".phx-client-error #client-error")
        }
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        Reconnecting...
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        title="Something went wrong"
        phx-disconnected={
          show(".phx-server-error #server-error")
          |> JS.remove_attribute("hidden", to: ".phx-server-error #server-error")
        }
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        Reconnecting...
      </.flash>
    </div>
    """
  end
end
