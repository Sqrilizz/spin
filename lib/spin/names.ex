defmodule Spin.Names do
  import Ecto.Changeset

  @format ~r/^[A-Za-z0-9_]{3,16}$/
  @message "must be 3-16 characters using letters, numbers or underscores"
  @blocked ~w(
    fuck shit bitch cunt asshole bastard dick pussy whore slut nigg faggot retard
    hitler nazi 1488 porn pedo rape molest boobs tits penis vagin sperm cumshot
    huy hui pizd pizdec ebal ebat eblan blyad bljad suka mudak govno gandon zalupa
    pidor pidar dolboeb nahui naxui chmo shlyuh
  )
  @leet %{
    "0" => "o",
    "1" => "i",
    "3" => "e",
    "4" => "a",
    "5" => "s",
    "7" => "t",
    "8" => "b"
  }

  def validate(changeset, field) do
    changeset =
      changeset
      |> validate_required([field])
      |> validate_format(field, @format, message: @message)

    name = get_field(changeset, field)

    if is_binary(name) and blocked?(name) do
      add_error(changeset, field, "is not allowed")
    else
      changeset
    end
  end

  def valid?(name) when is_binary(name) do
    Regex.match?(@format, name) and not blocked?(name)
  end

  def valid?(_name), do: false

  def blocked?(name) do
    compact = normalize(name)
    leet = normalize_leet(compact)
    Enum.any?(@blocked, &(String.contains?(compact, &1) or String.contains?(leet, &1)))
  end

  defp normalize(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9]/, "")
  end

  defp normalize_leet(name) do
    name
    |> String.graphemes()
    |> Enum.map_join(fn character -> Map.get(@leet, character, character) end)
  end
end
