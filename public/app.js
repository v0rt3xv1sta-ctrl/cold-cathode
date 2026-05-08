async function loadVideos() {
  const videosDiv = document.getElementById("videos")
  if (!videosDiv) return

  const res = await fetch("/api/videos")
  const videos = await res.json()

  videos.reverse()

  for (const video of videos) {
    const div = document.createElement("div")
    div.className = "video"

    div.innerHTML = `
      <h3>
        <a href="watch.html?id=${video.id}">
          ${video.title}
        </a>
      </h3>

      <p>${video.description}</p>

      <small>
        ${video.author}
      </small>
    `

    videosDiv.appendChild(div)
  }
}

loadVideos()
