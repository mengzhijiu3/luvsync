FROM oven/bun:1.2-alpine
WORKDIR /app
COPY package.json tsconfig.json ./
COPY src ./src
EXPOSE 3000
CMD ["bun", "run", "src/server.ts"]
