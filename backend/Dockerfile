FROM node:24-slim
WORKDIR /app
COPY package.json ./
COPY src ./src
COPY public ./public
RUN mkdir -p /app/data
ENV PORT=4000
ENV DB_PATH=/app/data/daily_dairy.sqlite
EXPOSE 4000
CMD ["node", "src/index.js"]
