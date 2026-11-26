defmodule PhoenixKitOG.Web.CSPInlineTagsTest do
  @moduledoc """
  The module's markup works under a host Content-Security-Policy that allows inline code by
  nonce only (`script-src 'self' 'nonce-…'`, see core's `guides/content-security-policy.md`):

    * no inline event handler (`oninput="…"`, `onclick="…"`) and no `javascript:` URL, in `lib/`
      or in the module's JS: no nonce can be put on an attribute. The markup names what it wants
      with a `data-pkog-*` attribute and `priv/static/assets/phoenix_kit_og.js` does it;
    * no inline `<script>` or `<style>`: the module renders none, and a new one needs the host's
      nonce (`PhoenixKitWeb.CSP.nonce/1`, feature-detected, as core releases before the nonce
      support have no such module).

  Modelled on core's `test/phoenix_kit_web/csp_inline_tags_test.exs`. `open_fresco`'s bundle
  (the second `js_sources/0` entry) is a dependency's file and is not scanned here.
  """
  use ExUnit.Case, async: true

  @bundle "priv/static/assets/phoenix_kit_og.js"
  @doc_heredoc ~r/@(?:moduledoc|doc|typedoc)\s+(?:~[sS])?"""\n.*?\n\s*"""/s

  # Files that handle `<script>` / `<style>` as text, not as markup they render. None today.
  @tags_as_data []

  @tag_opening ~r/<(script|style)\b[^>]*>/s

  # `onclick="…"`, `onclick='…'`, `onclick={…}`, and the same with spaces around `=` for the
  # events a browser knows (a bare `on\w+ =` would also match Elixir like `only = "x"`).
  @events ~w(click dblclick change input submit reset invalid select focus blur focusin focusout
             keydown keyup keypress load error scroll wheel resize toggle contextmenu copy cut
             paste drop) ++
            ~w(mousedown mouseup mouseover mouseout mousemove mouseenter mouseleave) ++
            ~w(touchstart touchend touchmove pointerdown pointerup pointermove) ++
            ~w(dragstart dragend dragover dragenter dragleave animationend transitionend)
  @handler Regex.compile!("\\son[a-z]+=[\"'{]|\\son(?:#{Enum.join(@events, "|")})\\s*=\\s*[\"'{]")
  @js_url ~r/\b(?:href|src|action|formaction)\s*=\s*["'{]\s*["']?\s*javascript:/i

  test "no inline <script> or <style> in lib/ is written without a nonce" do
    offenders =
      for path <- Path.wildcard("lib/**/*.{ex,heex}"),
          path not in @tags_as_data,
          {opening, number} <- tag_openings(path),
          not String.contains?(opening, "src="),
          not (opening =~ "CSP.nonce(" or opening =~ "CSP.attr("),
          do: "#{path}:#{number}"

    assert offenders == [],
           "inline tags without the host's nonce:\n" <> Enum.join(offenders, "\n")
  end

  test "no markup in lib/ carries an inline event handler" do
    offenders =
      for path <- Path.wildcard("lib/**/*.{ex,heex}"),
          {line, number} <- path |> File.read!() |> code_lines(),
          not (line =~ ~r/^\s*(#|iex>|\.\.\.>)/),
          line =~ @handler or line =~ @js_url,
          do: "#{path}:#{number}"

    assert offenders == [],
           "inline handlers (no nonce covers them; use a `data-pkog-*` attribute handled in " <>
             "#{@bundle}, a hook or a `phx-` binding):\n" <> Enum.join(offenders, "\n")
  end

  test "the module's JS builds no markup with an inline handler and no <style> or <script>" do
    offenders =
      for {line, number} <- @bundle |> File.read!() |> String.split("\n") |> Enum.with_index(1),
          not (line =~ ~r{^\s*(//|\*)}),
          line =~ ~r/\son[a-z]+=\\?["']/ or line =~ ~r/createElement\(["'](?:style|script)["']\)/ or
            line =~ ~r/["'`]<(?:style|script)\b/,
          do: "#{@bundle}:#{number}"

    assert offenders == [], Enum.join(offenders, "\n")
  end

  test "the scans see what they are for" do
    assert ~s|<input oninput="this.nextElementSibling.value = this.value" />| =~ @handler
    assert ~s|<button onclick={go()}>| =~ @handler
    assert ~s|<a href="javascript:void(0)">| =~ @js_url
    refute ~s|<input phx-debounce="200" data-pkog-mirror="next" />| =~ @handler
    assert Regex.match?(@tag_opening, "<style>\n.a{}")
  end

  test "the colour fields name their mirror and the bundle handles it" do
    template = File.read!("lib/phoenix_kit_og/web/editor_live/template.ex")

    # Two forms (an element's colour, the canvas colour), a picker and a text field in each.
    assert length(Regex.scan(~r/data-pkog-mirror="next"/, template)) == 2
    assert length(Regex.scan(~r/data-pkog-mirror="previous"/, template)) == 2

    bundle = File.read!(@bundle)

    used =
      for path <- Path.wildcard("lib/**/*.{ex,heex}"),
          [attr] <- Regex.scan(~r/data-pkog-[a-z-]+/, File.read!(path)),
          uniq: true,
          do: attr

    for attr <- used do
      assert bundle =~ ~s("#{attr}"),
             "#{attr} is rendered but #{@bundle} has no listener for it"
    end
  end

  # Every opening `<script …>` / `<style …>` of the file with the line it starts on.
  defp tag_openings(path) do
    source = path |> File.read!() |> markup_source()

    for [{start, length}] <- Regex.scan(@tag_opening, source, return: :index, capture: :first) do
      line = source |> binary_part(0, start) |> String.split("\n") |> length()
      {binary_part(source, start, length), line}
    end
  end

  # The source with what is not markup blanked, line numbers kept: documentation, HEEx
  # comments and Elixir comment lines (a tag there is prose).
  defp markup_source(source) do
    blank = fn text -> String.replace(text, ~r/[^\n]/, "") end

    source
    |> then(&Regex.replace(@doc_heredoc, &1, blank))
    |> then(&Regex.replace(~r/<%!--.*?--%>/s, &1, blank))
    |> then(&Regex.replace(~r/^[ \t]*#[^\n]*$/m, &1, ""))
  end

  # Lines of the file with `@moduledoc`/`@doc` heredocs and HEEx comments blanked: a tag there
  # is an example, not markup.
  defp code_lines(source) do
    blank = fn text -> String.replace(text, ~r/[^\n]/, "") end

    source
    |> then(&Regex.replace(@doc_heredoc, &1, blank))
    |> then(&Regex.replace(~r/<%!--.*?--%>/s, &1, blank))
    |> String.split("\n")
    |> Enum.with_index(1)
  end
end
