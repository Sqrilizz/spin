defmodule SpinWeb.EventHostLive do
  use SpinWeb, :live_view

  import SpinWeb.WheelUI

  alias Spin.{Events, Rooms}
  alias SpinWeb.EventLinks

  def mount(%{"id" => id}, _session, socket) do
    user = socket.assigns.current_scope.user

    case Events.get_hosted_event(user.id, id) do
      nil ->
        {:ok,
         socket
         |> put_flash(:error, "Event not found.")
         |> push_navigate(to: ~p"/events")}

      event ->
        if connected?(socket), do: Events.subscribe(event.id)

        participants = Events.list_participants(event)
        spin = Rooms.snapshot(event.id)
        winners = Events.list_winners(event, 8)
        join_url = EventLinks.join_url(socket, event.code)

        {:ok,
         assign(socket,
           page_title: event.title,
           event: event,
           participants: participants,
           count: length(participants),
           spin: spin,
           wheel_names: wheel_names(spin, participants),
           winners: winners,
           latest_winner: List.first(winners),
           winner: nil,
           join_url: join_url,
           screen_url: EventLinks.screen_url(socket, event.code),
           overlay_url: EventLinks.overlay_url(socket, event.code)
         )}
    end
  end

  def handle_info({:spin_started, spin}, socket) do
    {:noreply,
     assign(socket,
       spin: spin,
       wheel_names: spin.names,
       winner: nil
     )}
  end

  def handle_info({:spin_finished, _spin, winner}, socket) do
    participants = Events.list_participants(socket.assigns.event)
    winners = Events.list_winners(socket.assigns.event, 8)

    {:noreply,
     assign(socket,
       spin: nil,
       winner: winner,
       participants: participants,
       count: length(participants),
       wheel_names: Enum.map(participants, & &1.display_name),
       winners: winners,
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
    {:noreply,
     socket
     |> put_flash(:info, "Event deleted.")
     |> push_navigate(to: ~p"/events")}
  end

  def handle_info(:spin_again, socket) do
    {:noreply, start_spin(socket)}
  end

  def handle_event("spin", _params, socket) do
    {:noreply, start_spin(socket)}
  end

  def handle_event("spin_again", _params, socket) do
    Process.send_after(self(), :spin_again, 650)
    {:noreply, assign(socket, winner: nil)}
  end

  def handle_event("close_winner", _params, socket) do
    {:noreply, assign(socket, winner: nil)}
  end

  def handle_event("toggle_registration", _params, socket) do
    event = socket.assigns.event

    case Events.update_event(event, %{registration_open: !event.registration_open}) do
      {:ok, updated} ->
        {:noreply, assign(socket, event: updated)}

      {:error, _changeset} ->
        {:noreply, put_flash(socket, :error, "Could not update registration.")}
    end
  end

  def handle_event("toggle_rename", _params, socket) do
    event = socket.assigns.event

    case Events.update_event(event, %{allow_rename: !event.allow_rename}) do
      {:ok, updated} ->
        {:noreply, assign(socket, event: updated)}

      {:error, _changeset} ->
        {:noreply, put_flash(socket, :error, "Could not update renaming.")}
    end
  end

  def handle_event("set_duration", %{"seconds" => seconds}, socket) do
    with {value, ""} <- Integer.parse(seconds),
         true <- value in 2..20,
         {:ok, updated} <-
           Events.update_event(socket.assigns.event, %{spin_duration: value * 1_000}) do
      {:noreply, assign(socket, event: updated)}
    else
      _other ->
        {:noreply, put_flash(socket, :error, "Spin time must be between 2 and 20 seconds.")}
    end
  end

  def handle_event("kick", %{"id" => id}, %{assigns: %{spin: nil}} = socket) do
    case Integer.parse(id) do
      {participant_id, ""} ->
        case Events.kick_participant(socket.assigns.event, participant_id) do
          {:ok, _participant} ->
            {:noreply, put_flash(socket, :info, "Player removed.")}

          {:error, _reason} ->
            {:noreply, put_flash(socket, :error, "Could not remove that player.")}
        end

      _other ->
        {:noreply, put_flash(socket, :error, "Invalid player.")}
    end
  end

  def handle_event("kick", _params, socket) do
    {:noreply, put_flash(socket, :error, "Wait for the wheel to stop.")}
  end

  def handle_event("clear_participants", _params, %{assigns: %{spin: nil}} = socket) do
    {:ok, _deleted} = Events.clear_participants(socket.assigns.event)

    {:noreply,
     assign(socket,
       participants: [],
       count: 0,
       wheel_names: [],
       winner: nil
     )}
  end

  def handle_event("clear_participants", _params, socket) do
    {:noreply, put_flash(socket, :error, "Wait for the wheel to stop.")}
  end

  def handle_event("delete_event", _params, %{assigns: %{spin: nil}} = socket) do
    event = socket.assigns.event

    case Events.delete_event(event) do
      {:ok, _deleted} ->
        Rooms.stop(event.id)

        {:noreply,
         socket
         |> put_flash(:info, "Event deleted.")
         |> push_navigate(to: ~p"/events")}

      {:error, _changeset} ->
        {:noreply, put_flash(socket, :error, "Could not delete the event.")}
    end
  end

  def handle_event("delete_event", _params, socket) do
    {:noreply, put_flash(socket, :error, "Wait for the wheel to stop.")}
  end

  def handle_event("kick_winner", _params, socket) do
    winner = socket.assigns.winner

    with %{} = winner <- winner,
         %{} = participant <-
           Enum.find(socket.assigns.participants, &(&1.display_name == winner.display_name)),
         {:ok, _deleted} <- Events.kick_participant(socket.assigns.event, participant.id) do
      {:noreply,
       socket
       |> assign(winner: nil)
       |> put_flash(:info, "Winner removed from the wheel.")}
    else
      _other -> {:noreply, put_flash(socket, :error, "Could not remove the winner.")}
    end
  end

  def render(assigns) do
    ~H"""
    <div class="page">
      <div class="page-head">
        <div>
          <div class="mb-3 flex flex-wrap items-center gap-3">
            <.link href={~p"/events"} class="nav-link px-0">Your events</.link>
            <span class="event-code">{@event.code}</span>
          </div>
          <h1 class="display-title page-title">{@event.title}</h1>
          <p :if={@event.description}>{@event.description}</p>
        </div>
        <div class="flex flex-wrap gap-2">
          <a class="btn btn-ghost btn-sm" href={@join_url} target="_blank">Player view</a>
          <a class="btn btn-ghost btn-sm" href={@screen_url} target="_blank">Screen</a>
          <a class="btn btn-ghost btn-sm" href={@overlay_url} target="_blank">OBS overlay</a>
        </div>
      </div>

      <div class="event-layout">
        <div class="wheel-column">
          <div class="sticky-wheel">
            <.wheel
              names={@wheel_names}
              spin={@spin}
              count={@count}
              size="lg"
              id={"host-wheel-#{@event.id}"}
            />
          </div>
          <p class="caption">
            <%= cond do %>
              <% @spin -> %>
                Spinning now. The winner appears on every connected screen.
              <% @latest_winner -> %>
                Last winner: {@latest_winner.display_name}
              <% true -> %>
                Share the code so players can join the wheel.
            <% end %>
          </p>
        </div>

        <div class="side-column">
          <section class="panel">
            <p class="eyebrow">Host controls</p>
            <h2 class="panel-title text-3xl">Spin the wheel</h2>
            <p class="muted mt-2 text-sm">
              The server picks the winner and syncs the same result everywhere.
            </p>
            <button
              class="btn btn-primary btn-lg mt-5 w-full"
              type="button"
              phx-click="spin"
              disabled={@spin != nil or @count < 2}
            >
              <.icon name="hero-arrow-path" class="size-5" />
              {if @spin, do: "Spinning...", else: "Spin"}
            </button>
            <p class="caption mt-2">
              <%= cond do %>
                <% @spin -> %>
                  Hang on until the result arrives.
                <% @count < 2 -> %>
                  At least two players are needed.
                <% true -> %>
                  Ready when you are.
              <% end %>
            </p>

            <div class="toggle-row mt-4">
              <div class="toggle-copy">
                <span>Registration</span>
                <small>Allow new players to join</small>
              </div>
              <input
                id="toggle-registration"
                type="checkbox"
                class="toggle toggle-primary"
                checked={@event.registration_open}
                phx-click="toggle_registration"
              />
            </div>

            <div class="toggle-row">
              <div class="toggle-copy">
                <span>Renaming</span>
                <small>Let players change their nickname</small>
              </div>
              <input
                id="toggle-rename"
                type="checkbox"
                class="toggle toggle-primary"
                checked={@event.allow_rename}
                phx-click="toggle_rename"
              />
            </div>

            <div class="mt-4">
              <div class="flex items-center justify-between">
                <span class="text-xs font-bold opacity-60">Spin time</span>
                <span class="text-xs font-bold text-primary">
                  {div(@event.spin_duration, 1_000)}s
                </span>
              </div>
              <div class="duration-presets">
                <button
                  :for={seconds <- [2, 4, 6, 8, 12, 20]}
                  type="button"
                  class={[
                    "duration-btn",
                    div(@event.spin_duration, 1_000) == seconds && "is-active"
                  ]}
                  phx-click="set_duration"
                  phx-value-seconds={seconds}
                >
                  {seconds}s
                </button>
              </div>
            </div>

            <div class="mt-5 flex flex-wrap gap-4 text-xs">
              <button
                class="text-btn"
                type="button"
                phx-click="clear_participants"
                data-confirm="Remove all players from the wheel?"
              >
                Clear players
              </button>
              <button
                class="text-btn danger-link"
                type="button"
                phx-click="delete_event"
                data-confirm="Delete this event and all its winner history?"
              >
                Delete event
              </button>
            </div>
          </section>

          <.participants_panel
            participants={@participants}
            current_user_id={@current_scope.user.id}
            kick_event="kick"
          />

          <section :if={@winners != []} class="panel">
            <div class="panel-head">
              <h2>Winner history</h2>
            </div>
            <ul class="winner-history">
              <li :for={winner <- @winners}>
                <span>{winner.display_name}</span>
                <time>{Calendar.strftime(winner.spun_at, "%d %b, %H:%M")}</time>
              </li>
            </ul>
          </section>

          <section class="panel">
            <div class="panel-head">
              <h2>Invite players</h2>
            </div>
            <p class="join-link">{@join_url}</p>
            <div class="mt-3 flex flex-wrap gap-2">
              <button
                id="copy-join-link"
                type="button"
                class="btn btn-ghost btn-sm"
                phx-hook="Copy"
                data-copy={@join_url}
              >
                Copy link
              </button>
              <a class="btn btn-ghost btn-sm" href={@screen_url} target="_blank">Open screen</a>
              <a class="btn btn-ghost btn-sm" href={@overlay_url} target="_blank">
                OBS overlay
              </a>
            </div>
            <div class="qr-row mt-4">
              <.qr url={@join_url} />
              <p class="muted text-xs">Scan to join the wheel<br />or open the code above.</p>
            </div>
          </section>
        </div>
      </div>
    </div>

    <.winner_overlay winner={@winner} close_event="close_winner">
      <:actions>
        <button class="btn btn-ghost" phx-click="kick_winner">Remove winner</button>
        <button class="btn btn-primary" phx-click="spin_again">Spin again</button>
      </:actions>
    </.winner_overlay>
    """
  end

  defp wheel_names(spin, _participants) when is_map(spin), do: spin.names
  defp wheel_names(_spin, participants), do: Enum.map(participants, & &1.display_name)

  defp start_spin(socket) do
    case Rooms.spin(socket.assigns.event.id, socket.assigns.current_scope.user.id) do
      {:ok, _spin} ->
        socket

      {:error, :not_enough_participants} ->
        put_flash(socket, :error, "At least two players are needed.")

      {:error, :spinning} ->
        put_flash(socket, :error, "The wheel is already spinning.")

      {:error, _reason} ->
        put_flash(socket, :error, "Could not start the spin.")
    end
  end
end
