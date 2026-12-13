defmodule SpinWeb.EventScreenLive do
  use SpinWeb, :live_view

  import SpinWeb.WheelUI

  alias Spin.{Events, Rooms}
  alias SpinWeb.EventLinks

  def mount(%{"code" => code}, _session, socket) do
    case Events.get_event_by_code(code) do
      nil ->
        {:ok, push_navigate(socket, to: ~p"/")}

      event ->
        if connected?(socket), do: Events.subscribe(event.id)

        participants = Events.list_participants(event)
        spin = Rooms.snapshot(event.id)
        winners = Events.list_winners(event, 1)
        join_url = EventLinks.join_url(socket, event.code)

        {:ok,
         assign(socket,
           page_title: event.title,
           event: event,
           overlay: false,
           participants: participants,
           count: length(participants),
           spin: spin,
           wheel_names: wheel_names(spin, participants),
           winner: nil,
           latest_winner: List.first(winners),
           join_url: join_url,
           display_url: String.replace(join_url, ~r{^https?://}, "")
         )}
    end
  end

  def handle_params(params, _uri, socket) do
    {:noreply, assign(socket, overlay: params["overlay"] == "1")}
  end

  def handle_info({:spin_started, spin}, socket) do
    {:noreply, assign(socket, spin: spin, wheel_names: spin.names, winner: nil)}
  end

  def handle_info({:spin_finished, _spin, winner}, socket) do
    participants = Events.list_participants(socket.assigns.event)
    winners = Events.list_winners(socket.assigns.event, 1)

    {:noreply,
     assign(socket,
       spin: nil,
       winner: winner,
       participants: participants,
       count: length(participants),
       wheel_names: Enum.map(participants, & &1.display_name),
       latest_winner: List.first(winners)
     )}
  end

  def handle_info({:participants_changed, _event_id}, socket) do
    participants = Events.list_participants(socket.assigns.event)

    {:noreply,
     assign(socket,
       participants: participants,
       count: length(participants),
       wheel_names: wheel_names(socket.assigns.spin, participants)
     )}
  end

  def handle_info({:event_updated, event}, socket) do
    if event.id == socket.assigns.event.id do
      {:noreply, assign(socket, event: event)}
    else
      {:noreply, socket}
    end
  end

  def handle_info(:event_deleted, socket) do
    {:noreply, push_navigate(socket, to: ~p"/")}
  end

  def render(assigns) do
    ~H"""
    <div class={["screen-root", @overlay && "is-overlay"]}>
      <header class="screen-header">
        <div class="screen-header-left">
          <a href="/" class="brand">
            <img src={~p"/images/logo.svg"} alt="" />
            <span>spin</span>
          </a>
          <span class="screen-event-title">{@event.title}</span>
        </div>
        <div class="screen-header-right">
          <span class="badge badge-neutral">{player_count(@count)}</span>
          <button
            id="screen-fullscreen"
            type="button"
            class="screen-icon-btn"
            phx-hook="Fullscreen"
            title="Toggle fullscreen (F)"
            aria-label="Toggle fullscreen"
          >
            <.icon name="hero-arrows-pointing-out" class="size-4" />
          </button>
        </div>
      </header>

      <main class="screen-stage">
        <.wheel
          names={@wheel_names}
          spin={@spin}
          count={@count}
          size="lg"
          id={"screen-wheel-#{@event.id}"}
        />
        <p class="screen-caption">
          <%= cond do %>
            <% @spin -> %>
              Spinning...
            <% @latest_winner -> %>
              Last winner: {@latest_winner.display_name}
            <% true -> %>
              Join from your phone and wait for your turn.
          <% end %>
        </p>
      </main>

      <footer class="screen-footer">
        <div class="screen-join">
          <span class="screen-join-label">Join at</span>
          <strong>{@display_url}</strong>
          <span class="credit">by sqrilizz</span>
        </div>
        <.qr url={@join_url} />
      </footer>
    </div>

    <.winner_overlay winner={@winner} transparent={@overlay} />
    """
  end

  defp wheel_names(spin, _participants) when is_map(spin), do: spin.names
  defp wheel_names(_spin, participants), do: Enum.map(participants, & &1.display_name)
end
