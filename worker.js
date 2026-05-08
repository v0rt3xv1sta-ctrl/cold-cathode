export default {
  async fetch(request, env) {
    const url = new URL(request.url)

    if (url.pathname === "/api/videos") {
      if (request.method === "GET") {
        const list = await env.VIDEOS.list()
        const videos = []

        for (const key of list.keys) {
          const value = await env.VIDEOS.get(key.name)
          videos.push(JSON.parse(value))
        }

        return Response.json(videos)
      }

      if (request.method === "POST") {
        const body = await request.json()

        const id = crypto.randomUUID()

        const video = {
          id,
          title: body.title,
          description: body.description,
          embed: body.embed,
          author: body.author,
          views: 0,
          created: Date.now()
        }

        await env.VIDEOS.put(id, JSON.stringify(video))

        return Response.json({ success: true, id })
      }
    }

    return env.ASSETS.fetch(request)
  }
}
